import Foundation
import UIKit

// MARK: - Errors

enum GeminiError: LocalizedError {
    case missingKey
    case invalidResponse(Int, String)
    case noContent
    case encodingFailed
    case decodingFailed(String)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .missingKey:
            "API anahtarı bulunamadı. Config/Secrets.xcconfig dosyasını kontrol et."
        case .invalidResponse(let code, _):
            "Yıldızlarla bağlantı kurulamadı (kod \(code)). Lütfen tekrar dene."
        case .noContent:
            "Fal şu an yorumlanamadı. Lütfen tekrar dene."
        case .encodingFailed:
            "İstek hazırlanamadı."
        case .decodingFailed:
            "Gelen yanıt çözümlenemedi. Lütfen tekrar dene."
        case .network(let m):
            "Bağlantı hatası: \(m)"
        }
    }
}

// MARK: - Service

/// Calls the Gemini generateContent REST endpoint (multimodal + structured JSON).
/// The key is read from Info.plist and ships inside the app binary.
/// Move these calls behind your own server before you release an app.
actor GeminiService {
    static let shared = GeminiService()

    /// Needs a model that accepts images and returns structured JSON.
    private let model = "gemini-flash-latest"
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 120
        self.session = URLSession(configuration: config)
    }

    private var endpoint: URL {
        URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")!
    }

    // MARK: Public API

    /// Plain-text generation (dream, horoscope, tarot narrative).
    func generateText(system: String, user: String, temperature: Double = 0.9) async throws -> String {
        let body = RequestBody(
            systemInstruction: .init(parts: [.init(text: system)]),
            contents: [.init(parts: [.init(text: user)])],
            generationConfig: .init(temperature: temperature, responseMimeType: nil, responseSchema: nil)
        )
        return try await send(body)
    }

    /// Structured JSON generation with a responseSchema.
    func generateJSON(system: String, user: String, schema: JSONSchema, temperature: Double = 0.85) async throws -> String {
        let body = RequestBody(
            systemInstruction: .init(parts: [.init(text: system)]),
            contents: [.init(parts: [.init(text: user)])],
            generationConfig: .init(temperature: temperature, responseMimeType: "application/json", responseSchema: schema)
        )
        return try await send(body)
    }

    /// Multimodal: image + text, structured JSON out (coffee cup reading).
    func generateFromImage(system: String, user: String, image: UIImage, schema: JSONSchema, temperature: Double = 0.85) async throws -> String {
        guard let jpeg = image.resizedJPEG(maxDimension: 1024, quality: 0.8) else {
            throw GeminiError.encodingFailed
        }
        let base64 = jpeg.base64EncodedString()
        let body = RequestBody(
            systemInstruction: .init(parts: [.init(text: system)]),
            contents: [.init(parts: [
                .init(inlineData: .init(mimeType: "image/jpeg", data: base64)),
                .init(text: user)
            ])],
            generationConfig: .init(temperature: temperature, responseMimeType: "application/json", responseSchema: schema)
        )
        return try await send(body)
    }

    // MARK: Transport

    private func send(_ body: RequestBody) async throws -> String {
        guard Secrets.hasGeminiKey else { throw GeminiError.missingKey }

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Secrets.geminiAPIKey, forHTTPHeaderField: "x-goog-api-key")

        do {
            req.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw GeminiError.encodingFailed
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw GeminiError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw GeminiError.invalidResponse(-1, "")
        }
        guard (200..<300).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? ""
            throw GeminiError.invalidResponse(http.statusCode, msg)
        }

        do {
            let decoded = try JSONDecoder().decode(ResponseBody.self, from: data)
            guard let text = decoded.candidates?.first?.content?.parts?.compactMap(\.text).joined(),
                  !text.isEmpty else {
                throw GeminiError.noContent
            }
            return text
        } catch let e as GeminiError {
            throw e
        } catch {
            throw GeminiError.decodingFailed(error.localizedDescription)
        }
    }
}

// MARK: - Request / Response Codables

private struct RequestBody: Encodable {
    let systemInstruction: SystemInstruction?
    let contents: [Content]
    let generationConfig: GenerationConfig

    struct SystemInstruction: Encodable { let parts: [Part] }

    struct Content: Encodable { let parts: [Part] }

    struct Part: Encodable {
        var text: String? = nil
        var inlineData: InlineData? = nil
        enum CodingKeys: String, CodingKey {
            case text
            case inlineData = "inline_data"
        }
    }

    struct InlineData: Encodable {
        let mimeType: String
        let data: String
        enum CodingKeys: String, CodingKey {
            case mimeType = "mime_type"
            case data
        }
    }

    struct GenerationConfig: Encodable {
        let temperature: Double
        let responseMimeType: String?
        let responseSchema: JSONSchema?
    }
}

private struct ResponseBody: Decodable {
    let candidates: [Candidate]?
    struct Candidate: Decodable { let content: Content? }
    struct Content: Decodable { let parts: [Part]? }
    struct Part: Decodable { let text: String? }
}

// MARK: - JSON Schema (Encodable, recursive)

/// A minimal Encodable JSON Schema for Gemini's responseSchema.
indirect enum JSONSchema: Encodable {
    case object(properties: [String: JSONSchema], required: [String])
    case array(of: JSONSchema)
    case string(enumValues: [String]? = nil)
    case integer(min: Int? = nil, max: Int? = nil)
    case boolean

    enum CodingKeys: String, CodingKey {
        case type, properties, required, items, format
        case enumValues = "enum"
        case minimum, maximum
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .object(properties, required):
            try c.encode("object", forKey: .type)
            try c.encode(properties, forKey: .properties)
            if !required.isEmpty { try c.encode(required, forKey: .required) }
        case let .array(of):
            try c.encode("array", forKey: .type)
            try c.encode(of, forKey: .items)
        case let .string(enumValues):
            try c.encode("string", forKey: .type)
            if let enumValues { try c.encode(enumValues, forKey: .enumValues) }
        case let .integer(min, max):
            try c.encode("integer", forKey: .type)
            if let min { try c.encode(min, forKey: .minimum) }
            if let max { try c.encode(max, forKey: .maximum) }
        case .boolean:
            try c.encode("boolean", forKey: .type)
        }
    }
}

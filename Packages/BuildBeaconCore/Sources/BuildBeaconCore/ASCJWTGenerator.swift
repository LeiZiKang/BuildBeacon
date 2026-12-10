import CryptoKit
import Foundation

/// App Store Connect API credentials (read-only Developer or App Manager key recommended).
public struct ASCCredentials: Codable, Equatable, Sendable {
    public var issuerID: String
    public var keyID: String
    public var privateKeyPEM: String

    public init(issuerID: String, keyID: String, privateKeyPEM: String) {
        self.issuerID = issuerID.trimmingCharacters(in: .whitespacesAndNewlines)
        self.keyID = keyID.trimmingCharacters(in: .whitespacesAndNewlines)
        self.privateKeyPEM = privateKeyPEM.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var isComplete: Bool {
        !issuerID.isEmpty && !keyID.isEmpty && privateKeyPEM.contains("PRIVATE KEY")
    }
}

public enum ASCJWTError: Error, LocalizedError, Equatable {
    case emptyCredentials
    case invalidPEMKey

    public var errorDescription: String? {
        switch self {
        case .emptyCredentials:
            return "Issuer ID, Key ID, and .p8 private key are all required."
        case .invalidPEMKey:
            return "Could not parse the .p8 private key. Verify it is an ES256 App Store Connect key."
        }
    }
}

/// Generates short-lived ES256 JWTs for the App Store Connect REST API using Apple CryptoKit.
public enum ASCJWTGenerator {
    /// Signs an ES256 JWT valid for `lifetime` seconds (Apple allows up to 1200s; default 900s).
    public static func makeToken(
        credentials: ASCCredentials,
        now: Date = Date(),
        lifetime: TimeInterval = 900
    ) throws -> String {
        guard credentials.isComplete else { throw ASCJWTError.emptyCredentials }

        let privateKey: P256.Signing.PrivateKey
        do {
            privateKey = try P256.Signing.PrivateKey(pemRepresentation: credentials.privateKeyPEM)
        } catch {
            throw ASCJWTError.invalidPEMKey
        }

        let header = JWTHeader(alg: "ES256", kid: credentials.keyID, typ: "JWT")
        let issuedAt = Int(now.timeIntervalSince1970)
        let expiresAt = issuedAt + Int(min(max(lifetime, 60), 1200))
        let payload = JWTPayload(
            iss: credentials.issuerID,
            iat: issuedAt,
            exp: expiresAt,
            aud: "appstoreconnect-v1"
        )

        let encoder = JSONEncoder()
        let headerPart = try encoder.encode(header).base64URLEncodedString()
        let payloadPart = try encoder.encode(payload).base64URLEncodedString()
        let signingInput = "\(headerPart).\(payloadPart)"

        let signature = try privateKey.signature(for: Data(signingInput.utf8))
        let signaturePart = signature.rawRepresentation.base64URLEncodedString()
        return "\(signingInput).\(signaturePart)"
    }
}

private struct JWTHeader: Encodable {
    let alg: String
    let kid: String
    let typ: String
}

private struct JWTPayload: Encodable {
    let iss: String
    let iat: Int
    let exp: Int
    let aud: String
}

extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

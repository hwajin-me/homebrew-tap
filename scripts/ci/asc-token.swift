import CryptoKit
import Foundation

extension Data {
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

let environment = ProcessInfo.processInfo.environment
guard let path = environment["ASC_KEY_PATH"],
      let identifier = environment["ASC_KEY_ID"],
      let issuer = environment["ASC_ISSUER_ID"] else {
    fputs("Missing App Store Connect API credentials.\n", stderr)
    exit(1)
}

let pem = try String(contentsOfFile: path, encoding: .utf8)
let key = try P256.Signing.PrivateKey(pemRepresentation: pem)
let now = Int(Date().timeIntervalSince1970)
let header = try JSONSerialization.data(withJSONObject: ["alg": "ES256", "kid": identifier, "typ": "JWT"])
let claims = try JSONSerialization.data(withJSONObject: [
    "iss": issuer, "aud": "appstoreconnect-v1", "iat": now, "exp": now + 300,
])
let signingInput = "\(header.base64URL).\(claims.base64URL)"
let signature = try key.signature(for: Data(signingInput.utf8))
print("\(signingInput).\(signature.rawRepresentation.base64URL)")

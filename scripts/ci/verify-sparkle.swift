import CryptoKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 4,
      let publicKey = Data(base64Encoded: arguments[2]),
      let signature = Data(base64Encoded: arguments[3]),
      let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey),
      let archive = try? Data(contentsOf: URL(fileURLWithPath: arguments[1]), options: .mappedIfSafe),
      key.isValidSignature(signature, for: archive) else {
    fputs("Sparkle signature does not match the app's public key.\n", stderr)
    exit(1)
}

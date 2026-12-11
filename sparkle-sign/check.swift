// Checks an EdDSA signature of a file with a public key, as Sparkle does:
// check.swift <public key> <file> <signature>, the key and signature in
// base64. Exits 0 when it checks, 1 when it doesn't, 2 on bad arguments.
import CryptoKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 4,
    let publicKeyData = Data(base64Encoded: arguments[1]),
    let signature = Data(base64Encoded: arguments[3]),
    let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData)
else {
    FileHandle.standardError.write(
        Data("check.swift <public key> <file> <signature>, the key and signature in base64\n".utf8))
    exit(2)
}
guard let file = try? Data(contentsOf: URL(fileURLWithPath: arguments[2]), options: .alwaysMapped) else {
    FileHandle.standardError.write(Data("Can't read \(arguments[2])\n".utf8))
    exit(2)
}
exit(publicKey.isValidSignature(signature, for: file) ? 0 : 1)

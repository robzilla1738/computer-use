import AuxComputerUseC

// Verify the distributed module and static library without selecting a window.
guard auxcu_v1_abi_version() == 1 else { fatalError("Unexpected ABI version") }
var session: OpaquePointer?
let status = auxcu_v1_create(0, 0, 0, &session)
guard status == AUXCU_INVALID_ARGUMENT, session == nil else {
    fatalError("Unexpected result for an invalid target")
}
print("SwiftPM binary client loaded C ABI 1.")

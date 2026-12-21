# Changelog

eider-smithy's versions (semver). Before 1.0 the MAJOR.MINOR is the Eider toolchain's it goes
with (`eider` in eider.toml), the PATCH its own.

## Unreleased (0.10.0)

Needs Eider 0.10.3 or newer (`smithy.rules` uses `std.regex`).

- `smithy.client`, `smithy.rules`, `smithy.xml`, `smithy.codec`: moved from eider-aws
  (`aws.endpoints` is now `smithy.rules`), with an `RpcV2Cbor` protocol and the `Credentials`
  error renamed `Auth` (#1).
- `smithy.idl`, `smithy.model`, `smithy.prelude`: read Smithy models from the IDL (2.0 and
  2.1) and the JSON AST, assemble them (mixins, `apply`, elided members) and flatten them;
  checked against Smithy's 95 IDL conformance fixtures (#2).

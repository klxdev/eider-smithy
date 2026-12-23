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
- `smithy.cbor`: CBOR reader and writer for rpcv2Cbor (#4).
- `smithy.client.Request`: `host_prefix` and `compress`; `smithy.codec`: `md5_b64`,
  `header_list_plain`, `split_http_dates`, `by_key` (#5).
- Server generation for restJson1 and awsJson1_0/1_1 (`smithy-gen server`, the runtime
  `smithy.server`): a trait per service and an `http.Handler` that checks the constraint
  traits and answers Smithy's validation errors; `smithy-gen client` for services that are
  not AWS's; `examples/notes` and `docs/servers.md` (#6).
  Smithy's server protocol tests run with `scripts/server-protocol.sh`; what does not pass
  is listed in `docs/servers.md`.
- `smithy-gen` (`tools/smithy-gen/`): the code generator as an Eider program, a port of
  eider-aws's `scripts/codegen.py` that writes the same modules byte for byte for the 11
  services eider-aws ships (`scripts/gen-check.sh`), from JSON AST or `.smithy` models (#3).
  `aws-protocol-tests --tests` writes eider-aws's protocol test programs too, so eider-aws no
  longer has a Python generator.

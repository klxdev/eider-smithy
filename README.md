# eider-smithy

[Smithy](https://smithy.io) for [Eider](https://github.com/klxdev/eider-lang): describe an
API in Smithy, and get Eider clients and servers for it. One package, `smithy`.

The plan and its issues are in [#7](https://github.com/klxdev/eider-smithy/issues/7).
[eider-aws](https://github.com/klxdev/eider-aws) is built on it.

| Module | What |
|---|---|
| `smithy.idl` | the Smithy IDL (2.0 and 2.1) read into Smithy's JSON AST |
| `smithy.model` | a model from JSON AST documents or `.smithy` files: shapes, traits, mixins, `apply`, elided members, flattening |
| `smithy.prelude` | Smithy's prelude (`smithy.api`) |
| `smithy.client` | the types generated clients use (`Request`, `Response`, `Error`, `Protocol`) and reading each protocol's errors |
| `smithy.rules` | the endpoint rules engine, with the standard library and the AWS rules functions |
| `smithy.xml` | an XML reader and writer (DOCTYPEs refused) |
| `smithy.cbor` | CBOR (RFC 8949) reader and writer, for rpcv2Cbor |
| `smithy.eventstream` | AWS event stream framing (`application/vnd.amazon.eventstream`), with its checksums |
| `smithy.server` | the runtime generated servers use |
| `smithy.compress` | `@requestCompression` for generated clients of non-AWS services |
| `smithy.authn`, `smithy.sigv4` | authentication for generated servers and clients |
| `smithy.codec` | the encodings the protocols share: timestamps, numbers, blobs, JSON members, query forms, REST labels and headers |

## Clients and servers

`smithy-gen client` and `smithy-gen server` generate both sides of a restJson1, awsJson or rpcv2Cbor
service from its model: see [docs/servers.md](docs/servers.md) and `examples/notes`; the guide starts with a walkthrough from an empty directory. When the model has
authentication traits (bearer, API key, basic, SigV4), the server verifies callers and the client
sends credentials; a model without them gets a server that authenticates nobody.

## smithy-gen

`tools/smithy-gen/` is the code generator, an Eider program (a package of its own,
`smithy_gen`; `sh scripts/build.sh` builds it as `target/bin/smithy-gen`). It reads models with
`smithy.model` (JSON AST, or `.smithy` files through `smithy.idl`) and writes one Eider client
module per service: a type per structure and union with its constructor, the protocol's
serializers and deserializers (awsJson1_0, awsJson1_1, awsQuery, ec2Query (clients), restJson1, restXml (clients), rpcv2Cbor), a function
per operation, `<op>_pages` for paginated operations and `wait_<name>` for waiters.

```sh
target/bin/smithy-gen aws <api-models-aws checkout> [-o dir] [service ...]
target/bin/smithy-gen aws-protocol-tests <smithy checkout | their JSON AST> [-o dir] [--tests dir] [module ...]
target/bin/smithy-gen model --module <name> [--dir <models dir>] [--service <shape id>] \
    [--header <file>] [-o out.ei] <file.json|file.smithy> ...
```

`aws` writes eider-aws's 13 service modules (`sts.ei`, `dynamodb.ei`, ..., or the model
directories named) to `dir`; `aws-protocol-tests` writes eider-aws's clients for Smithy's AWS
protocol test services (`tests/protocol/json10.ei`, ...) and, with `--tests`, their test
programs (`protocol_json10_test.ei` and `.out`: every client request and response case of
`smithy.test`, `suite.ei`); `model` writes the module for one
service of the given files. A model with `.smithy` files is read as `scripts/smithy-ast.ei
--flatten` writes it (shapes and object keys sorted), the JSON AST other tools see.
`gen.ei` is the protocol-independent core; `aws.ei` is the AWS layer: the module's header and
imports (`aws.client` as the SigV4 runtime, `aws.partitions`), `Client` and `new`, the
protocol and signing name from the `aws.*` traits, S3's bucket in the host, and the endpoint
rule set as `RULES`. A generator for other Smithy services is another such layer over the
same core (`gen.Options`: the protocol, the call that sends a request, whether AWS's traits
count).

eider-aws's service modules and protocol tests are its output (eider-aws's
`scripts/generate.sh`):

- `sh scripts/gen-check.sh [api-models-aws checkout] [eider-aws checkout] [smithy checkout]`
  generates the 13 services, the protocol test clients and their test programs (from the
  `.smithy` files and from smithy-ast's JSON AST of them) and compares each with eider-aws's
  committed file
  (`git show $EIDER_AWS_REF:<file>`, HEAD by default; the models and smithy are fetched into
  `target/` at the pinned commits when not given, and eider-aws defaults to `../eider-aws`).
  The 13 services take about half a second to generate.
- `scripts/test.sh` checks the fixtures in `tools/smithy-gen/tests` offline: each model, as IDL
  and as JSON AST, gives the module committed next to it (the `.ei`).

## Using it

It needs Eider 0.10.3 or newer (`eider = ">=0.10.3, <0.11"`): `smithy.rules` matches region
patterns with `std.regex`, which the toolchain has from 0.10.2 on, and 0.10.3 is the first
that reads a patch floor.

```toml
[deps.smithy]
git = "https://github.com/klxdev/eider-smithy.git"
version = "0.10.1"
uses = ["clock", "fs", "io", "net", "threads"]
```

## How it's tested

- `smithy.idl` and `smithy.model` pass Smithy's IDL conformance fixtures: each of the 95
  `.smithy` files in smithy-model's `loader/valid` reads to the same model as its `.json`, or
  flattens to its `.flattened.smithy` (`tests/idl_test.ei`, generated with the fixtures by
  `scripts/idl-suite.py` at a pinned commit; `tests/fixtures/idl/SOURCE.md`).
- `smithy.cbor` decodes all of RFC 8949's Appendix A examples and refuses malformed input
  (`tests/cbor_test.ei`).
- `smithy.rules` passes aws-c-sdkutils' rules-engine cases (`tests/rules_engine_test.ei`,
  generated by `scripts/rules-suite.py` at a pinned commit).
- Generated servers run Smithy's server protocol and malformed-request tests
  (`scripts/server-protocol.sh`; results in [docs/servers.md](docs/servers.md)).
- `smithy.xml` and `smithy.codec` have their own cases (`tests/xml_test.ei`,
  `tests/codec_test.ei`).

## Developing

```sh
sh scripts/build.sh     # fetch the dependencies, check every module, build target/bin/smithy-gen
sh scripts/test.sh      # build, then run tests/*.ei against their .out files, and smithy-gen's fixtures
sh scripts/gen-check.sh # smithy-gen's output against eider-aws's generated modules
```

## Licence

Copyright 2026 klxdev. Licensed under the [Apache License, Version 2.0](LICENSE).
Material from other projects, such as test data and code generated from their definitions,
stays under its own licence.

# Changelog

eider-smithy's versions (semver). Before 1.0 the MAJOR.MINOR is the Eider toolchain's it goes
with (`eider` in eider.toml), the PATCH its own.

## 0.10.2

Works with Eider 0.10.3 and newer; 0.10.6 is recommended.

- `client.Request` has a `proof` (`client.Proof`): AWS credentials, none, a bearer token, or either. smithy-gen sets it for
  AWS services from `@auth`, `@optionalAuth` and the service's schemes. **Breaking** for code that builds the record itself
  rather than with `client.request`.
- smithy-gen, AWS clients: S3 Control's account goes into the host once; Glacier's version header, account and tree
  hash; API Gateway's `Accept`; Route 53's IDs without their path.
- smithy-gen, AWS clients: operations with an event stream each way (restJson1), and output event
  streams over rpcv2Cbor. The functions return a `...Stream`, on eider-aws's `aws.streaming` and
  `client.duplex`.
- smithy-gen, AWS clients: `<operation>_from` for every streamed blob, also where the signature covers its hash.
- smithy-gen: an event with more than one `@eventHeader` member no longer gives code that doesn't compile.

## 0.10.1

Works with Eider 0.10.3 and newer; 0.10.6 is recommended.

- **Breaking** for servers and clients generated from a model with authentication traits (listed
  below), which 0.10.0 ignored: once generated again, a server's `handler` takes `Verifiers` and
  each of its methods an `authn.Caller`, and a client has a `credentials` field. A model
  without these traits needs no change to your code.
- Needs eider-http 0.10.2, which fixes a hang in the HTTP/2 client.
- `smithy-gen aws` also generates eider-aws's DynamoDB Streams module (`dynamodbstreams`).
- `smithy-gen aws` with no service named generates every model in the api-models-aws checkout;
  a module is named after its model directory without dashes. All 459 generate.
- Shapes named like the toolchain's own types (`Task`, `Hash`, ...) get `Shape` appended, and
  members named `module`, `null` or `comptime` get `_`: 9 services didn't type-check before.
- An optional number in the query isn't sent while it has its default: Data Exchange's lists
  failed with `maxResults=0`.
- smithy-gen, AWS clients of awsJson services: operations with an output event stream are
  generated, returning a `<Operation>Stream` read as events arrive (CloudWatch Logs
  `StartLiveTail`, `GetLogObject`). They use eider-aws's `aws.streaming`.
- smithy-gen, AWS clients of restJson1 and restXml services: `open_<operation>` for operations
  whose output is an event stream or a `@streaming` blob, returning a `...Stream` that reads it
  as it arrives. The functions that read it whole stay. And `<operation>_from`, which sends a
  `@streaming` blob as it is read, for S3 and for operations with `aws.auth#unsignedPayload`.
- smithy-gen, AWS: `aws.sqs` checks the MD5 checksums SQS returns, on eider-aws's
  `aws.message_md5`.
- Generated servers and clients follow the model's authentication traits (`@auth`,
  `@optionalAuth`, `@httpBearerAuth`, `@httpApiKeyAuth`, `@httpBasicAuth`, `aws.auth#sigv4`).
  New runtime modules `smithy.authn` and `smithy.sigv4`; the package now depends on `crypto`;
  `examples/vault` (eider-lang#287).
- `authn.jwt_verifier` requires an issuer and an audience; `authn.sigv4_verifier` requires the
  hosts the server answers to.
- `smithy-gen` refuses a service or operation trait nothing defines, and warns when a server has
  no authentication.

## 0.10.0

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
- Generated clients and servers: optional lists and maps are `Option`; `@default` values are
  filled in (servers) and start the constructors; `@sparse` collections hold `Option`s;
  `@uniqueItems` is checked; `@requestCompression` requests are decompressed (the package now
  depends on `compression`). Servers have `guarded` and `handler_for` to authenticate
  requests; `handler` authenticates nobody. Smithy's `httpMalformedRequestTests` run too.
- `smithy-gen` fills `smithy.rules#operationContextParams` endpoint parameters from the input.
- rpcv2Cbor clients and servers, ec2Query clients, and output event streams
  (`smithy.eventstream`) for restJson1 and restXml clients: the events arrive together, once
  the response has ended, so a stream that runs until the caller stops it (StartLiveTail) is
  not generated. Input event streams are not either (#4).
- A generated non-AWS client applies `@endpoint`'s host prefix and `@requestCompression`
  (`smithy.compress`), which it ignored.
- `smithy-gen` defines `smithy.framework#ValidationException` when a model names it without
  bringing it.
- `smithy-gen` (`tools/smithy-gen/`): the code generator as an Eider program, a port of
  eider-aws's `scripts/codegen.py` that wrote the same modules byte for byte for the 11
  services eider-aws ships (`scripts/gen-check.sh`), from JSON AST or `.smithy` models (#3).
  `aws-protocol-tests --tests` writes eider-aws's protocol test programs too, so eider-aws no
  longer has a Python generator.

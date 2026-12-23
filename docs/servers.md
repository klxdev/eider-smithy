# Clients and servers from a Smithy model

`smithy-gen` turns a model into Eider for both sides of a service. `examples/notes` is a
complete one: a model, the two generated modules, a handler and an end-to-end test.

    smithy-gen server -o server.ei model/notes.smithy
    smithy-gen client -o client.ei model/notes.smithy

The protocols are `restJson1`, `awsJson1_0` and `awsJson1_1` (the service's
`aws.protocols#...` trait). `--service <shape id>` picks one of several services. Commit the
output and don't edit it. A package using it depends on `smithy` (granted `clock`, `io`),
`json` and `http`.

## Server

The module has the model's types, an error union per operation (`PutNoteError`), a trait
named after the service, and `handler`:

    impl server.NotesService for Store {
        fn get_note(self, input: server.GetNoteInput) -> Result[server.GetNoteOutput, server.GetNoteError] { ... }
        // one method per operation
    }

    let h = server.handler(store.new())   // an http.Handler

`h` runs under `http.server` or `http.service`, which give TLS, limits, logs, metrics and
draining. Every connection calls the same value, so shared state needs a `std.sync` lock.

A method may declare `net, io, clock, threads, fs` or less. It answers a modeled error with
that error's variant (`GetNoteError_NoSuchNote(...)`), which goes out with the model's
status. `..._Internal(message)` is a 500 whose message is not sent. Authentication is not
generated: wrap the handler in your own.

### What a request is checked for

| Problem | Answer |
|---|---|
| no operation matches | 404 `UnknownOperationException` |
| wrong `Content-Type` / impossible `Accept` | 415 / 406 |
| not JSON, a value of the wrong type, a union without exactly one member | 400 `SerializationException` |
| `@required`, `@length`, `@range`, `@pattern`, enum values | 400 `ValidationException`, every failure in `fieldList` |

## Client

    let c = client.new("http://127.0.0.1:8080").unwrap()
    let out = client.get_note(c, client.new_get_note_input(String.from("a1")))

One attempt per call, no signing. For AWS services use eider-aws.

## Not generated yet

`@default` values, `@uniqueItems`, event streams, streaming bodies, request compression,
`@endpoint` host prefixes on the server, rpcv2Cbor and the XML protocols. A `@pattern` that
`std.regex` can't compile is not enforced. A member of a list or map that is `null` in a
`@sparse` one is dropped.

## Smithy's protocol tests

`sh scripts/server-protocol.sh` runs the server side of Smithy's `httpRequestTests` and
`httpResponseTests` against generated servers. `tests/server-protocol/*.out` lists every
case. Passing, failing, skipped: awsJson1_0 36/8/2, awsJson1_1 88/7/7, restJson1 197/12/15.

The failures, by cause:

| Cases | Cause |
|---|---|
| `*Defaults*` | `@default` values are not filled in, in requests or responses |
| `RestJsonListsEmpty` | an optional list or map that is empty is left out of the body (the generated types can't tell it from an absent one) |
| `RestJsonIgnoreQueryParamsInResponse` | an `@httpQuery` member of an output is left out of the body instead of written to it |
| `RestJsonHttpEmptyPrefixHeadersResponseServer` | with an empty `@httpPrefixHeaders` prefix, a map entry is sent beside the header a member binds, not replaced by it |
| `RestJsonHttpWithEmptyStructurePayload`, `...WithHeadersButNoPayload` | a `{}` body reads as a present, empty structure payload; the two cases want different things for it |
| `AwsJson11*Error` | `__type` is the full shape id; these cases expect the short name |
| `AwsJson10EndpointTrait*`, the awsJson `SDKApp*` and request `*Defaults*` cases | the request has no `X-Amz-Target`, so it can't be routed |
| `SDKApp*_restJson1` | written for clients: the case gives no compressed body to read |
| `AwsJson11IntEnums`, `parses_the_request_id_from_the_response`, `RestJsonHttpPayloadWithUnsetUnion` | the response case expects a request header, a request id, or `Content-Length`, which the handler's response doesn't carry (the HTTP server adds `Content-Length`) |

Skipped cases hold a NaN, which never equals itself, or a `null` in a list, map or member,
which the generated types don't keep.

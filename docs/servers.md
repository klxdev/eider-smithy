# Clients and servers from a Smithy model

`smithy-gen` turns a model into Eider for both sides of a service. `examples/notes` is a
complete one: a model, the two generated modules, a handler and an end-to-end test.

    smithy-gen server -o server.ei model/notes.smithy
    smithy-gen client -o client.ei model/notes.smithy

The protocols are `restJson1`, `awsJson1_0`, `awsJson1_1` and `rpcv2Cbor` (the
service's `aws.protocols#...` or `smithy.protocols#rpcv2Cbor` trait). `--service <shape id>` picks one of several services. Commit the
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

An optional list or map is an `Option`, so an empty one and an absent one stay apart. A member
with a `@default` is not optional: a request that leaves it out arrives with the default, and
the generated constructors start from it. A list or map that the model marks `@sparse` holds
`Option`s (the JSON protocols).

A method may declare `net, io, clock, threads, fs` or less. It answers a modeled error with
that error's variant (`GetNoteError_NoSuchNote(...)`), which goes out with the model's
status. `..._Internal(message)` is a 500 whose message is not sent.

### Authentication

**Nothing is authenticated by default.** `handler` calls your method for anyone who can reach
the port, whatever `@auth` or `@httpBearerAuth` the model has. Put the check in one of these,
which see each request (headers included) before its input is read:

    // a check in front of one service: None lets the request through
    let h = server.guarded(store, |op: str, r: http.Request| -> Option[http.Response] {
        if !authorized(r) { return Some(server.refuse(401, "Unauthorized", "a valid key is required")) }
        None
    })

    // or make the service per request, so that its methods know who is calling
    let h = server.handler_for(|op: str, r: http.Request| -> Result[Store, http.Response] { ... })

`op` is the operation's name (`"PutNote"`). `refuse` is for an answer the model doesn't name; for
a modeled error there is a function per error (`server.err_Forbidden(...)`).
`examples/notes/tests/notes_test.ei` uses them. Checking a credential (compare secrets in
constant time, verify a token) and TLS are the application's.

### What a request is checked for

| Problem | Answer |
|---|---|
| no operation matches | 404 `UnknownOperationException` |
| wrong `Content-Type` / impossible `Accept` | 415 / 406 |
| not JSON, a value of the wrong type, a union without exactly one member, a date-time with a UTC offset | 400 `SerializationException` |
| `@required`, `@length`, `@range`, `@pattern`, `@uniqueItems`, enum values | 400 `ValidationException`, every failure in `fieldList` |

## Client

    let c = client.new("http://127.0.0.1:8080").unwrap()
    let out = client.get_note(c, client.new_get_note_input(String.from("a1")))

Optional lists and maps are `Option`s here too. One attempt per call, no signing. For AWS services use eider-aws.

An operation with `@requestCompression` has its request's `Content-Encoding` undone, within
`compression.limits()`; a body that can't be decoded is refused.

## Not generated yet

Authentication, event streams, streaming bodies, `@endpoint` host prefixes on the server,
CBOR document values and the XML protocols. A `@pattern` that `std.regex` can't compile is not enforced.

## Smithy's protocol tests

`sh scripts/server-protocol.sh` runs, against generated servers, the server side of Smithy's
`httpRequestTests` and `httpResponseTests`, and its `httpMalformedRequestTests`.
`tests/server-protocol/*.out` lists every case. Passing, failing, skipped:

| Suite | Pass | Fail | Skip |
|---|---|---|---|
| awsJson1_0 | 38 | 6 | 2 |
| awsJson1_1 | 96 | 4 | 2 |
| restJson1 | 744 | 4 | 6 |
| restJson1 validation | 126 | 0 | 0 |
| rpcv2Cbor | 62 | 0 | 2 |

The failures come from how the cases are written, not from a known difference in what the
server does:

| Cases | Cause |
|---|---|
| `AwsJson10EndpointTrait*`, the awsJson `SDKApp*` cases, `AwsJson10ServerPopulates*DefaultsWhenMissingInRequestBody` | the request has no `X-Amz-Target`, so it can't be routed |
| `SDKApp*_restJson1` | written for clients: the case gives no compressed body to read |
| `RestJsonOmitsEmptyListQueryValues` | written for clients: the query holds nothing, and the case wants empty lists where a server reads absent ones |
| `AwsJson11IntEnums`, `parses_the_request_id_from_the_response` | the response case expects a request header or a request id |
| `RestJsonHttpPayloadWithUnsetUnion` | expects `Content-Length`, which the HTTP server adds, not the handler |

The skipped cases hold a NaN, which never equals itself.

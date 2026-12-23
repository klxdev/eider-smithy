# Clients and servers from a Smithy model

`smithy-gen` turns a model into Eider for both sides of a service. `examples/notes` is a
complete one: a model, the two generated modules, a handler and an end-to-end test.

## Build a service, start to finish

It needs Eider 0.10.3 or newer.

**1. The generator.** Build `smithy-gen` once, from a clone of this repository:

    git clone https://github.com/klxdev/eider-smithy.git
    cd eider-smithy && sh scripts/build.sh && export SMITHY_GEN=$PWD/target/bin/smithy-gen
    cd ..

**2. A package and its model.**

    eider new greet && cd greet

`greet.smithy`:

    $version: "2"

    namespace example.greet

    @aws.protocols#restJson1
    service Greeter {
        version: "2026-01-01"
        operations: [Greet]
    }

    @readonly
    @http(method: "GET", uri: "/greet/{name}")
    operation Greet {
        input := {
            @required
            @httpLabel
            @length(max: 20)
            name: String
        }
        output := {
            @required
            greeting: String
        }
    }

**3. Generate, and add the dependencies.**

    $SMITHY_GEN server -o server.ei greet.smithy
    $SMITHY_GEN client -o client.ei greet.smithy
    eider eider-pkg add smithy --git https://github.com/klxdev/eider-smithy.git --version 0.10.0 --uses clock,io
    eider eider-pkg add json --git https://github.com/klxdev/eider-json.git --version 0.10.0
    eider eider-pkg add http --git https://github.com/klxdev/eider-http.git --version 0.10.0 --uses clock,fs,io,net,threads

**4. The handler.** Replace `main.ei`:

    import std.io
    import std.net
    import std.service
    import std.task
    import http.server as listener
    import greet.server

    type Hello = { punctuation: String }

    impl server.GreeterService for Hello {
        fn greet(self, input: server.GreetInput) -> Result[server.GreetOutput, server.GreetError] {
            let mut g = String.from("hello, ")
            g.append(input.name.copy())
            g.append(self.punctuation.copy())
            Ok(server.GreetOutput(g))
        }
    }

    fn main() uses net, io, clock, threads, fs {
        let srv = listener.listen(net.ipv4(127, 0, 0, 1, 8080), listener.config()).unwrap()
        let stop = task.root()
        // SIGTERM or Ctrl-C stops the server once the requests in flight are answered
        let signals = service.cancel_on_term(stop).unwrap()
        io.outln("listening on http://127.0.0.1:8080".bytes())
        let _stats = srv.serve(server.handler(Hello(String.from("!"))), stop).unwrap()
        let _signal = signals.join()
    }

**5. Run it.**

    eider build main.ei -o greet-server && ./greet-server

and from another terminal:

    $ curl http://127.0.0.1:8080/greet/sam
    {"greeting":"hello, sam!"}

A name over 20 characters is answered with a 400 `ValidationException`, without your method
being called. From Eider, call it with the generated client:

    let c = client.new(String.from("http://127.0.0.1:8080")).unwrap()
    let out = client.greet(c, client.new_greet_input(String.from("sam")))

Change the model, run step 3's two `smithy-gen` lines again, and the compiler shows what the
handler has to follow. This model has no authentication traits, so anyone can call it: before real use, add them
(below) and TLS (`http.secure`).

## The parts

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

What a server checks depends on the model. It takes one of two forms.

**A model with no authentication traits gets no authentication.** `handler` calls your method for
anyone who can reach the port, and `smithy-gen` warns when it generates one. Add your own check
with `guarded` or `handler_for`, below.

**A model with `@auth`, `@httpBearerAuth`, `@httpApiKeyAuth`, `@httpBasicAuth` or
`aws.auth#sigv4`** gets a server that refuses callers it can't verify. It can't be built without a
verifier for each scheme it uses:

    let h = server.handler(store.new(), server.Verifiers(bearer, basic, api_key, sigv4))

Use `authn.jwt_verifier` for JWTs: it takes the issuer and the audience your service accepts.
`auth.jwt_verifier` checks neither unless you set them, so it takes a token the same keys signed
for another service.

`Verifiers` has only the fields the model needs, in that order:

| Field | Type | Ready-made |
|---|---|---|
| `bearer` | `http.auth.BearerVerifier` | `authn.jwt_verifier(validation, keys, issuer, audience)` (JWT), `auth.token_table(...)` |
| `basic` | `http.auth.BasicVerifier` | `auth.basic_table(...)` |
| `api_key` | `authn.ApiKeyVerifier` | `authn.api_key_table(...)` |
| `sigv4` | `authn.SigV4` | `authn.sigv4_verifier(region, hosts, lookup)` |

Each method then takes the verified caller after `self`: `authn.Caller`, with `scheme`,
`principal`, `scope` and `claims`. `examples/vault` uses every scheme.

The rules are Smithy's. An operation takes the schemes of its own `@auth`, else the service's
`@auth`, else every scheme the service declares. `@auth([])` leaves an operation open.
`@optionalAuth` also lets in a request with no credential at all, as `authn.anonymous()`; a
request with an `Authorization` header, a presigned URL's signature or the service's API key is
never anonymous, whatever scheme or letter case it uses. The first scheme the request carries a
credential for decides, so a bad token isn't rescued by a good API key.

A refusal is 401 `UnrecognizedClientException` with a `WWW-Authenticate` header, or 403
`AccessDeniedException` when a bearer verifier answers `Forbidden`. It happens before the input
is read. Deciding what a verified caller may do is your method's job.

What to know before relying on it:

- **Use TLS.** Bearer tokens, API keys and basic passwords travel as they are.
- **An API key in the query** (`in: "query"`) ends up in access logs and proxies. Prefer a header.
- **SigV4** accepts a request for 5 minutes either side of its date (`max_skew_secs`) and keeps no
  record of signatures, so a captured request can be replayed within that time. It must sign
  `host`, `x-amz-date`, the body, and each header it carries that is an `x-amz-` one,
  `Content-Type`, `Content-Encoding` or one the input is read from. Refused: unsigned and
  chunk-signed payloads, presigned URLs, SigV4a, and paths with `.`, `..` or empty segments.
- **SigV4 hosts.** The verifier lists the `Host` values the server answers to, and a request
  signed for any other is refused. Behind a proxy, list what the client signs and have the proxy
  pass `Host` through. Deployments that share keys, region, service name *and* host accept each
  other's requests.
- **SigV4 and repeats.** A signed header may appear once: send a list as one comma-separated
  value. A query parameter may repeat only when the input reads it as a list, and the order of
  its values is not signed. With `@httpQueryParams` of lists, any other name may repeat too,
  but not one bound to a single value; at most 256 different names are taken. A header the
  client's transport adds (`Content-Length`, `User-Agent`, `Accept-Encoding` and the like) need
  not be signed to be read by a `@httpPrefixHeaders` prefix.
- **SigV4 and prefix headers.** With an empty `@httpPrefixHeaders` prefix, the map also gets
  headers the transport adds after signing (such as `Accept-Encoding`); don't trust them.
- **No rate limit** on failed attempts.
- `httpDigestAuth`, `sigv4a`, `cognitoUserPools` and custom schemes aren't generated: an
  operation that takes only those is a generation error.
- **Generation fails** on a service or operation trait that nothing defines (a misspelling, a
  missing `use`), on other `aws.auth` traits such as `unsignedPayload`, on `@optionalAuth` in a
  service with no scheme, and on a SigV4 input header the client's transport sets
  (`Content-Length`, `Connection`, `Expect`, `Transfer-Encoding`).

With any model, `guarded(store, check)` runs your check first (None lets the request through), and
`handler_for(open)` makes the service per request. On a server with authentication both also get
the verifiers and the caller: `guarded(store, verifiers, check(op, caller, request))` and
`handler_for(verifiers, open(op, caller, request))`.

    let h = server.guarded(store, |op: str, r: http.Request| -> Option[http.Response] {
        if !authorized(r) { return Some(server.refuse(401, "Unauthorized", "a valid key is required")) }
        None
    })

`op` is the operation's name (`"PutNote"`). `refuse` is for an answer the model doesn't name; for
a modeled error there is a function per error (`server.err_Forbidden(...)`).
`examples/notes/tests/notes_test.ei` uses them.

### What a request is checked for

| Problem | Answer |
|---|---|
| no operation matches | 404 `UnknownOperationException` |
| wrong `Content-Type` / impossible `Accept` | 415 / 406 |
| not JSON, a value of the wrong type, a union without exactly one member, a date-time with a UTC offset | 400 `SerializationException` |
| `@required`, `@length`, `@range`, `@pattern`, `@uniqueItems`, enum values | 400 `ValidationException`, every failure in `fieldList` |

## Client

    let c = client.new(String.from("http://127.0.0.1:8080")).unwrap()
    let out = client.get_note(c, client.new_get_note_input(String.from("a1")))

Optional lists and maps are `Option`s here too. One attempt per call. For AWS services use eider-aws.

For a model with authentication traits, give the client its credentials; it attaches the one each
operation takes:

    let c = client.new(url).unwrap().with_bearer(token)
    // also with_api_key(key), with_basic(user, password),
    // with_sigv4(access_key_id, secret, session_token, region)

An operation whose scheme has no credential is sent without one, and the server refuses it.

An operation with `@requestCompression` has its request's `Content-Encoding` undone, within
`compression.limits()`; a body that can't be decoded is refused.

## Not generated yet

Digest and custom authentication schemes, event streams, streaming bodies, `@endpoint` host prefixes on the server,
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

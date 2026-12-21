$version: "2"

namespace example.echo

/// A service the fixture doesn't generate: smithy-gen takes the one --service names.
@aws.protocols#awsJson1_1
service EchoA {
    operations: [Ping]
}

/// Echo: no aws.api#service and no endpoint rules (as Smithy's protocol test services).
@aws.protocols#restJson1
service EchoB {
    version: "1"
    operations: [Echo, Ping]
}

@http(method: "GET", uri: "/echo/{id}")
@readonly
operation Echo {
    input := {
        @required
        @httpLabel
        id: String

        @httpQuery("color")
        color: String

        @httpQueryParams
        params: MultiMap
    }
    output := {
        value: Value
    }
}

@http(method: "POST", uri: "/ping")
operation Ping {
    input := {
        @httpQueryParams
        extra: StringMap

        @httpQueryParams
        more: MultiMap

        mode: Value
    }
}

union Value {
    text: String
    nothing: Unit
}

map StringMap {
    key: String
    value: String
}

map MultiMap {
    key: String
    value: StringList
}

list StringList {
    member: String
}

$version: "2"

namespace example.weather

/// Weather reports, as a <b>small</b> restJson1 service: smithy-gen's fixture.
@aws.api#service(sdkId: "Weather", endpointPrefix: "weather")
@aws.auth#sigv4(name: "weather")
@aws.protocols#restJson1
@smithy.api#title("Example Weather Service")
@smithy.rules#endpointRuleSet({
    version: "1.0"
    parameters: {
        Region: { builtIn: "AWS::Region", required: false, documentation: "The region \u00e9 {x}", type: "String" }
        Endpoint: { builtIn: "SDK::Endpoint", required: false, type: "String" }
    }
    rules: [
        {
            conditions: [{ fn: "isSet", argv: [{ ref: "Endpoint" }] }]
            endpoint: { url: { ref: "Endpoint" }, properties: {}, headers: {} }
            type: "endpoint"
        }
        {
            conditions: []
            endpoint: { url: "https://weather.{Region}.amazonaws.com", properties: {}, headers: {} }
            type: "endpoint"
        }
    ]
})
@paginated(inputToken: "nextToken", outputToken: "nextToken")
service Weather {
    version: "2026-01-01"
    resources: [City]
    operations: [PutReport, GetSummary]
}

resource City {
    identifiers: { cityId: CityId }
    read: GetCity
    list: ListCities
}

@pattern("^[A-Za-z0-9 ]+$")
string CityId

/// Reads a city. Then more text that is left out.
@readonly
@http(method: "GET", uri: "/cities/{cityId}")
@smithy.waiters#waitable(
    CityExists: {
        documentation: "Waits until the city exists."
        acceptors: [
            { state: "success", matcher: { output: { path: "name", expected: "x", comparator: "stringEquals" } } }
            { state: "retry", matcher: { errorType: "NoSuchCity" } }
            { state: "success", matcher: { success: true } }
        ]
        minDelay: 5
    }
)
operation GetCity {
    input := {
        @required
        @httpLabel
        cityId: CityId

        @httpHeader("X-Units")
        units: Units

        @httpQuery("at")
        @timestampFormat("epoch-seconds")
        at: Timestamp
    }
    output := {
        @required
        name: String

        coordinates: Coordinates

        @httpHeader("X-Updated")
        updated: Timestamp

        @httpPrefixHeaders("X-Meta-")
        meta: StringMap

        @httpResponseCode
        status: Integer

        parent: CityNode
    }
    errors: [NoSuchCity]
}

@readonly
@http(method: "GET", uri: "/cities?list=all")
@paginated(items: "items", pageSize: "pageSize")
operation ListCities {
    input := {
        @httpQuery("nextToken")
        nextToken: String

        @httpQuery("pageSize")
        pageSize: Integer

        @httpQuery("tag")
        tags: StringList
    }
    output := {
        nextToken: String
        items: CitySummaries
    }
}

@idempotent
@http(method: "PUT", uri: "/reports/{cityId}/{path+}")
@smithy.rules#staticContextParams(UseReports: { value: true }, Kind: { value: "report" })
operation PutReport {
    input := {
        @required
        @httpLabel
        cityId: CityId

        @required
        @httpLabel
        path: String

        @idempotencyToken
        @httpHeader("X-Token")
        token: String

        @smithy.rules#contextParam(name: "Region")
        region: String

        @httpPayload
        report: Report
    }
    output := {
        @httpPayload
        body: Blob
    }
}

@http(method: "POST", uri: "/summary")
operation GetSummary {
    input := {
        @jsonName("city_ids")
        cityIds: StringList

        reading: Reading

        @required
        count: Long

        ratio: Double

        enabled: Boolean

        attrs: Document

        @timestampFormat("date-time")
        since: Timestamp
    }
    output := {
        summary: String
        readings: ReadingMap
    }
}

@error("client")
@httpError(404)
structure NoSuchCity {
    message: String
}

structure Coordinates {
    @required
    lat: Double

    @required
    lon: Double
}

/// A node in a tree of cities.
structure CityNode {
    name: String
    parent: CityNode
    children: CityNodes
}

list CityNodes {
    member: CityNode
}

structure Report {
    @required
    text: String

    reading: Reading

    data: Blob
}

union Reading {
    celsius: Double
    text: String
    none: Empty
    nested: Reading
}

structure Empty {}

enum Units {
    METRIC = "metric"
    IMPERIAL = "imperial"
}

list StringList {
    member: String
}

map StringMap {
    key: String
    value: String
}

map ReadingMap {
    key: String
    value: Reading
}

list CitySummaries {
    member: CitySummary
}

structure CitySummary {
    @required
    cityId: CityId

    units: Units
}

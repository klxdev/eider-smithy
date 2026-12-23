$version: "2"

namespace example.names

use aws.protocols#restJson1

/// Shapes named like the toolchain's own types, and members named like its keywords.
@restJson1
service Names {
    version: "2026-12-23"
    operations: [GetTask, ListTasks]
}

@http(method: "POST", uri: "/task")
operation GetTask {
    input := {
        module: String
        null: String
        comptime: Boolean
    }
    output := {
        task: Task
        hash: Hash
    }
}

structure Task {
    module: String
}

structure Hash {
    default: Default
}

structure Default {
    null: String
}

/// `maxResults` isn't sent while it is 0, which its @range refuses.
@readonly
@http(method: "GET", uri: "/tasks")
operation ListTasks {
    input: ListTasksRequest
    output := {}
}

structure ListTasksRequest {
    @httpQuery("maxResults")
    maxResults: MaxResults = 0
}

@range(min: 1, max: 200)
@default(0)
integer MaxResults

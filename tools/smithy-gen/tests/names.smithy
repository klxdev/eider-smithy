$version: "2"

namespace example.names

use aws.protocols#restJson1

/// Shapes named like the toolchain's own types, and members named like its keywords.
@restJson1
service Names {
    version: "2026-12-23"
    operations: [GetTask]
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

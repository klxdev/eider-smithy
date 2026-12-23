// refused: SigV4 can't cover this input header
$version: "2"

namespace example.refused

use aws.auth#sigv4
use aws.protocols#restJson1

@restJson1
@sigv4(name: "x")
service Svc {
    version: "2026-01-01"
    operations: [Op]
}


@http(method: "POST", uri: "/op")
operation Op {
    input := {
        @httpHeader("Content-Length")
        n: String
    }
}

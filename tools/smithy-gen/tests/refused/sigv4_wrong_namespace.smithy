// refused: unknown or unsupported trait
$version: "2"

namespace example.refused


use aws.protocols#restJson1
use aws.api#sigv4

@restJson1
@sigv4(name: "x")
service Svc {
    version: "2026-01-01"
    operations: [Op]
}


@http(method: "POST", uri: "/op")
operation Op {

}

// refused: unknown or unsupported trait
$version: "2"

namespace example.refused


use aws.protocols#restJson1
use smithy.protocols#httpBearerAuth

@restJson1
@httpBearerAuth
service Svc {
    version: "2026-01-01"
    operations: [Op]
}


@http(method: "POST", uri: "/op")
operation Op {

}

// refused: unknown or unsupported trait
$version: "2"

namespace example.refused


use aws.protocols#restJson1

@restJson1
@httpBearerAuth
service Svc {
    version: "2026-01-01"
    operations: [Op]
}

@optionalAuht
@http(method: "POST", uri: "/op")
operation Op {

}

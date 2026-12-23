// refused: unknown or unsupported trait
$version: "2"

namespace example.refused


use aws.protocols#restJson1

@restJson1
@httpBearerAuht
service Svc {
    version: "2026-01-01"
    operations: [Op]
}


@http(method: "POST", uri: "/op")
operation Op {

}

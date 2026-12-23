// refused: declares no authentication scheme
$version: "2"

namespace example.refused


use aws.protocols#restJson1

@restJson1

service Svc {
    version: "2026-01-01"
    operations: [Op]
}

@optionalAuth
@http(method: "POST", uri: "/op")
operation Op {

}

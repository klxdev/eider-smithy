// refused: none of its authentication schemes can be generated
$version: "2"

namespace example.refused


use aws.protocols#restJson1

@restJson1
@aws.auth#sigv4a(name: "x")
service Svc {
    version: "2026-01-01"
    operations: [Op]
}


@http(method: "POST", uri: "/op")
operation Op {

}

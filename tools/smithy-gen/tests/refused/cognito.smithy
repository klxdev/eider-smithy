// refused: none of its authentication schemes can be generated
$version: "2"

namespace example.refused


use aws.protocols#restJson1

@restJson1
@aws.auth#cognitoUserPools(providerArns: ["arn:aws:cognito-idp:us-east-1:1:userpool/x"])
service Svc {
    version: "2026-01-01"
    operations: [Op]
}


@http(method: "POST", uri: "/op")
operation Op {

}

$version: "2"

namespace example.vault

use aws.auth#sigv4
use aws.protocols#restJson1

/// A secret keeper: what the model says about authentication.
@restJson1
@httpBearerAuth
@httpBasicAuth
@httpApiKeyAuth(name: "X-Api-Key", in: "header")
@sigv4(name: "vault")
@auth([httpBearerAuth, httpApiKeyAuth])
service Vault {
    version: "2026-01-01"
    operations: [Health, WhoAmI, Greet, Login, Sign, Lookup]
}

/// Open to anyone.
@auth([])
@readonly
@http(method: "GET", uri: "/health")
operation Health {
    output := {
        @required
        ok: Boolean
    }
}

/// The service's schemes.
@readonly
@http(method: "GET", uri: "/me")
operation WhoAmI {
    output := {
        @required
        caller: String
    }
}

/// Anonymous callers too.
@optionalAuth
@readonly
@http(method: "GET", uri: "/greet")
operation Greet {
    output := {
        @required
        caller: String
    }
}

@auth([httpBasicAuth])
@http(method: "POST", uri: "/login")
operation Login {
    output := {
        @required
        caller: String
    }
}

@auth([sigv4])
@http(method: "POST", uri: "/sign/{name}")
operation Sign {
    input := {
        @required
        @httpLabel
        name: String

        @httpQuery("v")
        version: String

        @httpHeader("Vault-Mode")
        mode: String

        note: String
    }
    output := {
        @required
        caller: String
    }
}

@auth([httpApiKeyAuth])
@readonly
@http(method: "GET", uri: "/lookup")
operation Lookup {
    output := {
        @required
        caller: String
    }
}

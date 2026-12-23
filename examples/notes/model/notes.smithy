$version: "2"

namespace example.notes

/// A small note keeper: what `smithy-gen client` and `smithy-gen server` make of a model.
@aws.protocols#restJson1
service Notes {
    version: "2026-01-01"
    operations: [PutNote, GetNote, ListNotes]
    errors: [Forbidden]
}

/// Creates or replaces a note.
@idempotent
@http(method: "PUT", uri: "/notes/{id}", code: 201)
operation PutNote {
    input := {
        @required
        @httpLabel
        id: NoteId

        @required
        @length(min: 1, max: 80)
        title: String

        stars: Stars

        tags: Tags

        content: Content

        @httpHeader("X-Author")
        author: String
    }
    output := {
        @required
        id: NoteId

        @httpHeader("X-Replaced")
        replaced: Boolean
    }
}

@readonly
@http(method: "GET", uri: "/notes/{id}")
operation GetNote {
    input := {
        @required
        @httpLabel
        id: NoteId
    }
    output := {
        @required
        note: Note
    }
    errors: [NoSuchNote]
}

@readonly
@http(method: "GET", uri: "/notes")
operation ListNotes {
    input := {
        @httpQuery("tag")
        tag: String

        @httpQuery("limit")
        @range(min: 1, max: 100)
        limit: Integer
    }
    output := {
        @required
        notes: NoteList
    }
}

structure Note {
    @required
    id: NoteId

    @required
    title: String

    stars: Stars

    tags: Tags

    content: Content
}

union Content {
    text: String
    items: Tags
}

list NoteList {
    member: Note
}

@length(max: 4)
list Tags {
    member: Tag
}

@pattern("^[a-z][a-z0-9-]*$")
string Tag

@pattern("^[a-z0-9]+$")
@length(min: 1, max: 16)
string NoteId

@range(min: 1, max: 5)
integer Stars

@error("client")
@httpError(404)
structure NoSuchNote {
    @required
    message: String
}

@error("client")
@httpError(403)
structure Forbidden {
    message: String
}

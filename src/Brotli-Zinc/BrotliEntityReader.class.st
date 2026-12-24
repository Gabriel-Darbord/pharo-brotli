"
I read the body of an HTTP message, and I open it when its `Content-Encoding` is `br`. I read any other body as my superclass does.

The limit of Zinc for the size of a body (`maximumEntitySize:` of a client) counts the opened bytes. So a small answer cannot fill the memory.
"
Class {
	#name : 'BrotliEntityReader',
	#superclass : 'ZnEntityReader',
	#category : 'Brotli-Zinc',
	#package : 'Brotli-Zinc'
}

{ #category : 'reading' }
BrotliEntityReader >> bodyStream [

	self isChunked ifTrue: [ ^ ZnChunkedReadStream on: stream ].
	^ self hasContentLength
		  ifTrue: [ ZnLimitedReadStream on: stream limit: self contentLength ]
		  ifFalse: [ stream ]
]

{ #category : 'testing' }
BrotliEntityReader >> isBrotli [

	^ (self headers singleAt: 'Content-Encoding' ifAbsent: [ '' ]) trimBoth sameAs: 'br'
]

{ #category : 'testing' }
BrotliEntityReader >> isIdentityEncoded [

	^ super isIdentityEncoded and: [ self isBrotli not ]
]

{ #category : 'reading' }
BrotliEntityReader >> pieceSize [
	"A stream of Zinc waits until it has as many bytes as I ask for. A reader of a stream wants what is there already."

	^ self isStreaming
		  ifTrue: [ 1 ]
		  ifFalse: [ 16384 ]
]

{ #category : 'reading' }
BrotliEntityReader >> readBrotliFrom: body [
	"Nothing may follow the Brotli data. Reading up to the end of the body also makes the connection ready for the next message."

	| brotli entity |
	brotli := BrotliReadStream on: body pieceSize: self pieceSize.
	entity := self readFrom: brotli usingType: self contentType andLength: nil.
	self isStreaming ifTrue: [ ^ entity ].
	brotli checkNothingFollows.
	self isChunked ifTrue: [ body extraHeaders ifNotNil: [ :fields | self headers addAll: fields ] ].
	^ entity
]

{ #category : 'private' }
BrotliEntityReader >> readEntityFromStream [
	"After an error, the rest of the body is still in the connection. It must not be taken for the next answer, so I close the connection."

	(self isBrotli and: [ self contentLength ~= 0 ]) ifFalse: [ ^ super readEntityFromStream ].
	^ [ self readBrotliFrom: self bodyStream ] ifCurtailed: [ stream close ]
]

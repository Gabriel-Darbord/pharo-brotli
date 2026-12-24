"
I test a client with a server in the same image. `encodings` has what each request accepted.
"
Class {
	#name : 'BrotliClientPlugTest',
	#superclass : 'TestCase',
	#instVars : [
		'server',
		'client',
		'plug',
		'encodings',
		'answer'
	],
	#category : 'Brotli-Zinc-Tests',
	#package : 'Brotli-Zinc-Tests'
}

{ #category : 'private' }
BrotliClientPlugTest >> answer: bytes [
	"The server sends these bytes and says that they are Brotli."

	answer := ZnResponse ok: (ZnEntity with: bytes type: ZnMimeType textPlain).
	answer headers at: 'Content-Encoding' put: 'br'
]

{ #category : 'private' }
BrotliClientPlugTest >> page [

	^ String streamContents: [ :stream |
			  1 to: 500 do: [ :each |
					  stream
						  << 'Line ';
						  print: each * each;
						  << ' of a page' ] ]
]

{ #category : 'running' }
BrotliClientPlugTest >> setUp [

	super setUp.
	encodings := OrderedCollection new.
	answer := ZnResponse ok: (ZnEntity text: self page).
	server := ZnServer startOn: 0.
	server delegate: (BrotliDelegate on: (ZnValueDelegate with: [ :request |
					  encodings add: (request headers at: 'Accept-Encoding' ifAbsent: [ nil ]).
					  answer ])).
	client := ZnClient new.
	client url: 'http://localhost:' , server serverSocket localPort asString.
	plug := BrotliClientPlug insertInto: client
]

{ #category : 'running' }
BrotliClientPlugTest >> tearDown [

	client ifNotNil: [ client close ].
	server ifNotNil: [ server stop ].
	super tearDown
]

{ #category : 'tests' }
BrotliClientPlugTest >> testAnotherReader [
	"A client that cannot open Brotli must not ask for it."

	client get.
	client beBinary.
	self assert: client get equals: self page asByteArray.
	self assert: encodings asArray equals: #( 'br, gzip' nil ).
	plug beBinary.
	self assert: client get equals: self page asByteArray.
	self assert: encodings last equals: 'br, gzip'
]

{ #category : 'tests' }
BrotliClientPlugTest >> testBinary [

	plug beBinary.
	self assert: client get equals: self page asByteArray.
	self assert: (client response headers at: 'Content-Encoding') equals: 'br'
]

{ #category : 'tests' }
BrotliClientPlugTest >> testGet [

	self assert: client get equals: self page.
	self assert: encodings last equals: 'br, gzip'.
	self assert: (client response headers at: 'Content-Encoding') equals: 'br'
]

{ #category : 'tests' }
BrotliClientPlugTest >> testLimit [
	"The limit of Zinc is for the opened bytes."

	self answer: (Brotli compress: (ByteArray new: 1000000)).
	client maximumEntitySize: 100000.
	self should: [ client get ] raise: ZnEntityTooLarge.
	plug beBinary.
	self should: [ client get ] raise: ZnEntityTooLarge
]

{ #category : 'tests' }
BrotliClientPlugTest >> testManyRequests [
	"All on one connection, so nothing may be left in it."

	#( 300 70000 5000 100000 300 ) do: [ :size |
			answer := ZnResponse ok: (ZnEntity text: (String new: size withAll: $a)).
			self assert: client get size equals: size ].
	self assert: encodings asSet asArray equals: #( 'br, gzip' )
]

{ #category : 'tests' }
BrotliClientPlugTest >> testNoContent [

	answer := ZnResponse noContent.
	self assert: client get isNil.
	answer := ZnResponse ok: (ZnEntity text: self page).
	client head.
	self assert: (client response headers at: 'Content-Encoding') equals: 'br'.
	self assert: client get equals: self page
]

{ #category : 'tests' }
BrotliClientPlugTest >> testOtherEncodings [

	server delegate: server delegate delegate.
	self assert: client get equals: self page.
	answer := ZnResponse ok: (ZnEntity text: self page).
	answer headers at: 'Content-Encoding' put: 'gzip'.
	answer headers at: 'Transfer-Encoding' put: 'chunked'.
	self assert: client get equals: self page
]

{ #category : 'tests' }
BrotliClientPlugTest >> testOwnEncodingsStay [

	client setAcceptEncodingGzip.
	client get.
	plug remove.
	client get.
	self assert: encodings asArray equals: #( 'br, gzip' 'gzip' )
]

{ #category : 'tests' }
BrotliClientPlugTest >> testOwnHookStays [

	| count |
	plug remove.
	count := 0.
	client prepareRequest: [ :request | count := count + 1 ].
	plug := BrotliClientPlug insertInto: client.
	client get.
	plug remove.
	client get.
	self assert: count equals: 2.
	self assert: encodings asArray equals: #( 'br, gzip' nil )
]

{ #category : 'tests' }
BrotliClientPlugTest >> testRange [

	client headerAt: 'Range' put: 'bytes=0-10'.
	client get.
	self assert: encodings last isNil
]

{ #category : 'tests' }
BrotliClientPlugTest >> testRemove [

	self assert: client get equals: self page.
	plug remove.
	self assert: client get equals: self page.
	self assert: encodings asArray equals: #( 'br, gzip' nil ).
	self deny: (client response headers includesKey: 'Content-Encoding').
	self assert: client prepareRequestHook isNil
]

{ #category : 'tests' }
BrotliClientPlugTest >> testStreaming [
	"Each part can be read before the server writes the next one."

	| next stream |
	next := Semaphore new.
	answer := ZnResponse ok: ((BrotliPartsEntity type: ZnMimeType textPlain)
			           block: [ :output |
					           1 to: 5 do: [ :each |
								           next wait: 5 seconds.
								           output nextPutAll: (ByteArray new: 100 withAll: each).
								           output flush ] ];
			           yourself).
	plug beStreaming.
	next signal.
	stream := client get.
	1 to: 5 do: [ :each |
			self assert: (stream next: 100) equals: (ByteArray new: 100 withAll: each).
			next signal ].
	self assert: stream atEnd
]

{ #category : 'tests' }
BrotliClientPlugTest >> testStreamingOfZinc [

	client streaming: true.
	self assert: client get upToEnd equals: self page asByteArray.
	self assert: encodings last isNil
]

{ #category : 'tests' }
BrotliClientPlugTest >> testWrongData [
	"The connection is not used again after an error."

	| good |
	good := Brotli compress: self page asByteArray.
	self answer: good allButLast.
	self should: [ client get ] raise: BrotliError.
	self answer: good , (ByteArray new: 10000).
	self should: [ client get ] raise: BrotliError.
	self answer: #[ 255 255 ] , (ByteArray new: 50000).
	self should: [ client get ] raise: BrotliError.
	self answer: good.
	self assert: client get equals: self page
]

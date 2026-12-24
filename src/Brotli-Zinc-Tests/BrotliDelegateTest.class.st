"
I test what a server sends, without a connection.
"
Class {
	#name : 'BrotliDelegateTest',
	#superclass : 'TestCase',
	#instVars : [
		'response'
	],
	#category : 'Brotli-Zinc-Tests',
	#package : 'Brotli-Zinc-Tests'
}

{ #category : 'private' }
BrotliDelegateTest >> answerFor: aString [

	^ self answerTo: (self request: aString)
]

{ #category : 'private' }
BrotliDelegateTest >> answerTo: aRequest [

	^ (BrotliDelegate on: (ZnValueDelegate with: [ :request | response ])) handleRequest: aRequest
]

{ #category : 'private' }
BrotliDelegateTest >> assertPacked: aResponse [
	"What comes over the wire is right."

	| bytes plain |
	self assert: (aResponse headers at: 'Content-Encoding') equals: 'br'.
	bytes := ByteArray streamContents: [ :stream | aResponse writeOn: stream ].
	plain := BrotliResponse readFrom: bytes readStream.
	self assert: plain contents equals: response contents
]

{ #category : 'private' }
BrotliDelegateTest >> assertPlain: aResponse [

	self deny: (aResponse headers includesKey: 'Content-Encoding').
	self assert: aResponse entity identicalTo: response entity
]

{ #category : 'private' }
BrotliDelegateTest >> page [

	^ String streamContents: [ :stream |
			  1 to: 50 do: [ :each |
					  stream
						  << 'Línea ';
						  print: each * each;
						  << ' of a page €' ] ]
]

{ #category : 'private' }
BrotliDelegateTest >> request: aString [

	^ self request: aString method: #GET
]

{ #category : 'private' }
BrotliDelegateTest >> request: aString method: aSymbol [

	| request |
	request := ZnRequest method: aSymbol url: 'http://localhost/'.
	request headers at: 'Accept-Encoding' put: aString.
	^ request
]

{ #category : 'running' }
BrotliDelegateTest >> setUp [

	super setUp.
	response := ZnResponse ok: (ZnEntity text: self page)
]

{ #category : 'tests' }
BrotliDelegateTest >> testAcceptEncoding [

	#( 'br' 'BR' 'gzip;q=1.0, br;q=0.5' 'br; q=0.001' ' deflate , br ' ) do: [ :field | self assertPacked: (self answerFor: field) ].
	#( '' 'gzip' 'brx' 'br;q=0' 'gzip, br ; Q=0.00' '*' ) do: [ :field | self assertPlain: (self answerFor: field) ].
	self assertPlain: (self answerTo: (ZnRequest get: 'http://localhost/')).
	self assertPacked: (self answerFor: #( 'gzip' 'br' ))
]

{ #category : 'tests' }
BrotliDelegateTest >> testCanBeRemoved [

	| server delegate |
	server := ZnServer on: 1701.
	delegate := server delegate.
	server delegate: (BrotliDelegate on: server delegate).
	server delegate: server delegate delegate.
	self assert: server delegate identicalTo: delegate
]

{ #category : 'tests' }
BrotliDelegateTest >> testHead [

	| packed |
	packed := self answerTo: (self request: 'br' method: #HEAD).
	self assert: (packed headers at: 'Content-Encoding') equals: 'br'.
	self deny: (packed headers includesKey: 'Content-Length')
]

{ #category : 'tests' }
BrotliDelegateTest >> testLeavesTheRest [

	response := ZnResponse ok: (ZnEntity text: 'short').
	self assert: (self answerFor: 'br') identicalTo: response.
	response := ZnResponse ok: (ZnEntity with: (ByteArray new: 1000) type: ZnMimeType imagePng).
	self assert: (self answerFor: 'br') identicalTo: response.
	response := ZnResponse noContent.
	self assert: (self answerFor: 'br') identicalTo: response.
	{
		('Content-Encoding' -> 'gzip').
		('Cache-Control' -> 'public, no-transform') } do: [ :field |
			self setUp.
			response headers at: field key put: field value.
			self assert: (self answerFor: 'br') identicalTo: response ].
	self setUp.
	response statusLine: (ZnStatusLine code: 206).
	self assert: (self answerFor: 'br') identicalTo: response
]

{ #category : 'tests' }
BrotliDelegateTest >> testLongBody [
	"It goes out in parts."

	| packed |
	response := ZnResponse ok: (ZnEntity text: (String new: 100000 withAll: $a)).
	packed := self answerFor: 'br'.
	self assert: (packed headers at: 'Transfer-Encoding') equals: 'chunked'.
	self deny: (packed headers includesKey: 'Content-Length').
	self assertPacked: packed
]

{ #category : 'tests' }
BrotliDelegateTest >> testOldClient [
	"HTTP/1.0 has no parts, so only a body of known length is changed."

	| request |
	request := self request: 'br'.
	request requestLine version: 'HTTP/1.0'.
	response := ZnResponse ok: (ZnEntity text: (String new: 100000 withAll: $a)).
	self assert: (self answerTo: request) headers contentLength < 100.
	self assertPacked: (self answerTo: request).
	response := ZnResponse ok: (ZnStreamingEntity type: ZnMimeType textPlain).
	self assertPlain: (self answerTo: request)
]

{ #category : 'tests' }
BrotliDelegateTest >> testPacksText [

	| packed |
	packed := self answerFor: 'gzip, br'.
	self assert: packed entity contentLength < response entity contentLength.
	self assert: packed headers contentLength equals: packed entity contentLength.
	self assert: packed contentType equals: response contentType.
	self assert: (packed headers at: 'Vary') equals: 'Accept-Encoding'.
	self assertPacked: packed
]

{ #category : 'tests' }
BrotliDelegateTest >> testTag [

	response headers at: 'ETag' put: '"abc"'.
	self assert: ((self answerFor: 'br') headers at: 'ETag') equals: 'W/"abc"'.
	self assert: ((self answerFor: 'gzip') headers at: 'ETag') equals: '"abc"'.
	response headers at: 'ETag' put: 'W/"abc"'.
	self assert: ((self answerFor: 'br') headers at: 'ETag') equals: 'W/"abc"'
]

{ #category : 'tests' }
BrotliDelegateTest >> testTheResponseIsNotChanged [
	"The delegate can give the same response to a client without Brotli."

	self assertPacked: (self answerFor: 'br').
	self deny: (response headers includesKey: 'Content-Encoding').
	self assertPlain: (self answerFor: 'gzip').
	self assertPacked: (self answerFor: 'br')
]

{ #category : 'tests' }
BrotliDelegateTest >> testUnknownLength [

	| packed |
	response := ZnResponse ok: (ZnStreamingEntity type: ZnMimeType textPlain).
	response headers clearContentLength.
	response entity stream: self page utf8Encoded readStream.
	packed := self answerFor: 'br'.
	self deny: (packed headers includesKey: 'Content-Length').
	packed := BrotliResponse readFrom: (ByteArray streamContents: [ :stream | packed writeOn: stream ]) readStream.
	self assert: packed contents equals: self page
]

{ #category : 'tests' }
BrotliDelegateTest >> testVary [

	{
		('Cookie' -> 'Cookie, Accept-Encoding').
		('accept-encoding, Cookie' -> 'accept-encoding, Cookie').
		('*' -> '*') } do: [ :pair |
			response headers at: 'Vary' put: pair key.
			self assert: ((self answerFor: 'gzip') headers at: 'Vary') equals: pair value ]
]

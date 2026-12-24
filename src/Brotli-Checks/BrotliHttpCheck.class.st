"
I check Zinc with Brotli against other programs. The other side is `checks/http.mjs`.

	BrotliHttpCheck new getFrom: 'http://localhost:8081'.
	BrotliHttpCheck new serveOn: 8082 for: 1 minute.
"
Class {
	#name : 'BrotliHttpCheck',
	#superclass : 'Object',
	#category : 'Brotli-Checks',
	#package : 'Brotli-Checks'
}

{ #category : 'private' }
BrotliHttpCheck >> answer: aRequest [

	| segments page response |
	segments := aRequest uri pathSegments.
	page := self pageOfSize: segments first asInteger.
	segments size = 1 ifTrue: [ ^ ZnResponse ok: (ZnEntity text: page) ].
	response := ZnResponse ok: (ZnStreamingEntity type: ZnMimeType textPlain).
	response entity stream: page asByteArray readStream.
	response headers clearContentLength.
	^ response
]

{ #category : 'checks' }
BrotliHttpCheck >> getFrom: aString [
	"Read pages of all kinds on one connection."

	| client |
	client := ZnClient new.
	BrotliClientPlug insertInto: client.
	^ [
		  String streamContents: [ :report |
				  #( '1000' '70000' '3000000' '200000/parts' '1' ) do: [ :path |
						  | page isRight |
						  page := client get: aString , '/' , path.
						  isRight := (client response headers at: 'Content-Encoding' ifAbsent: [ nil ]) = 'br' and: [
							             page = (self pageOfSize: (path splitOn: $/) first asInteger) ].
						  report
							  << (isRight
									   ifTrue: [ 'ok ' ]
									   ifFalse: [ 'BAD ' ]);
							  << path;
							  lf ] ] ] ensure: [ client close ]
]

{ #category : 'private' }
BrotliHttpCheck >> pageOfSize: anInteger [

	| number |
	number := 0.
	^ (String streamContents: [ :stream |
			   [ stream position < anInteger ] whileTrue: [
					   number := number + 1.
					   stream
						   << 'Line ';
						   print: number;
						   << ' of a page, with the number ';
						   print: number * number;
						   lf ] ]) first: anInteger
]

{ #category : 'checks' }
BrotliHttpCheck >> serveOn: aPort for: aDuration [

	| server |
	server := ZnServer on: aPort.
	server delegate: (BrotliDelegate on: (ZnValueDelegate with: [ :request | self answer: request ])).
	server start.
	[ aDuration wait ] ensure: [ server stop ]
]

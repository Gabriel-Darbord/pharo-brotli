"
I stand between a Zinc server and its delegate, and I send the answers of the delegate in Brotli to those who accept it. Zinc is not changed.

Plug me in, and remove me:

	server := ZnServer startOn: 1701.
	server delegate: (BrotliDelegate on: server delegate).
	client := ZnClient new.
	BrotliClientPlug insertInto: client.
	client get: 'http://localhost:1701/help'.
	client response headers at: 'Content-Encoding'. ""'br'""
	server delegate: server delegate delegate.
	server stop

I leave an answer as it is when

- the request does not name `br` in `Accept-Encoding`, or gives it the weight 0,
- the body is a picture, an archive or other data that is small already,
- the body is shorter than `minimumSize:`, 256 bytes unless you say so,
- the answer has a `Content-Encoding`, is a part of a file (206), or forbids it with `Cache-Control: no-transform`.

I read a short body whole and send it with its length. A longer one, or one of unknown length, goes out while it is read, if the client knows HTTP/1.1.

`level:` is a level of `BrotliEncoder`. The default is 2, because a server must answer fast.
"
Class {
	#name : 'BrotliDelegate',
	#superclass : 'Object',
	#instVars : [
		'delegate',
		'level',
		'minimumSize'
	],
	#category : 'Brotli-Zinc',
	#package : 'Brotli-Zinc'
}

{ #category : 'instance creation' }
BrotliDelegate class >> on: aDelegate [

	^ self new
		  setDelegate: aDelegate;
		  yourself
]

{ #category : 'testing' }
BrotliDelegate >> accepts: aRequest [
	"RFC 9110, section 12.5.3. A `*` is not enough: who can read Brotli says so."

	^ (self fieldsOf: 'Accept-Encoding' in: aRequest headers) anySatisfy: [ :field |
			  | parts |
			  parts := (field splitOn: $;) collect: [ :part | part trimBoth ].
			  (parts first sameAs: 'br') and: [ parts allButFirst noneSatisfy: [ :part | part asLowercase matchesRegex: 'q *= *0(\.0*)?' ] ] ]
]

{ #category : 'private' }
BrotliDelegate >> addVaryTo: headers [
	"A cache must not give the answer for one client to another one."

	| fields |
	fields := self fieldsOf: 'Vary' in: headers.
	(fields anySatisfy: [ :field | (field sameAs: 'Accept-Encoding') or: [ field = '*' ] ]) ifTrue: [ ^ self ].
	headers at: 'Vary' put: (', ' join: (fields copyWith: 'Accept-Encoding'))
]

{ #category : 'testing' }
BrotliDelegate >> canPack: aResponse [

	| entity headers |
	entity := aResponse entity ifNil: [ ^ false ].
	headers := aResponse headers.
	aResponse code = 206 ifTrue: [ ^ false ].
	(headers includesKey: 'Content-Encoding') ifTrue: [ ^ false ].
	(self has: 'no-transform' in: 'Cache-Control' of: headers) ifTrue: [ ^ false ].
	entity contentLength ifNotNil: [ :length | length < minimumSize ifTrue: [ ^ false ] ].
	^ self canPackType: entity contentType
]

{ #category : 'testing' }
BrotliDelegate >> canPackType: aMimeType [
	"Fonts in the old formats and WebAssembly are binary, and become much smaller. WOFF2 has Brotli inside."

	^ aMimeType isBinary not or: [ #( 'wasm' 'ttf' 'otf' 'vnd.ms-fontobject' ) includes: aMimeType sub ]
]

{ #category : 'accessing' }
BrotliDelegate >> delegate [

	^ delegate
]

{ #category : 'private' }
BrotliDelegate >> fieldsOf: aName in: headers [
	"The parts of a header between the commas. A header can be there more than once."

	| value |
	value := headers at: aName ifAbsent: [ ^ #(  ) ].
	value isString ifFalse: [ value := ', ' join: value ].
	^ (value splitOn: $,) collect: [ :field | field trimBoth ]
]

{ #category : 'request handling' }
BrotliDelegate >> handleRequest: aRequest [
	"The delegate can give the same response many times, so I change a copy."

	| response |
	response := delegate handleRequest: aRequest.
	(self canPack: response) ifFalse: [ ^ response ].
	response := response copy.
	self addVaryTo: response headers.
	(self accepts: aRequest) ifTrue: [ self pack: response for: aRequest ].
	^ response
]

{ #category : 'private' }
BrotliDelegate >> has: aField in: aName of: headers [

	^ (self fieldsOf: aName in: headers) anySatisfy: [ :field | field sameAs: aField ]
]

{ #category : 'initialization' }
BrotliDelegate >> initialize [

	super initialize.
	level := 2.
	minimumSize := 256
]

{ #category : 'accessing' }
BrotliDelegate >> level: anInteger [

	level := anInteger
]

{ #category : 'accessing' }
BrotliDelegate >> minimumSize: anInteger [
	"The length of the shortest body that I change, in bytes."

	minimumSize := anInteger
]

{ #category : 'private' }
BrotliDelegate >> mustSendInParts: aResponse for: aRequest [
	"A HEAD request needs only the headers."

	| length |
	length := aResponse entity contentLength ifNil: [ ^ true ].
	^ aRequest requestLine isHttp11 and: [ length > 65536 or: [ aRequest method = #HEAD ] ]
]

{ #category : 'private' }
BrotliDelegate >> pack: aResponse for: aRequest [

	| entity headers |
	entity := BrotliEntity on: aResponse entity level: level.
	headers := aResponse headers.
	(self mustSendInParts: aResponse for: aRequest)
		ifTrue: [
				aRequest requestLine isHttp11 ifFalse: [ ^ self ].
				headers at: 'Transfer-Encoding' put: 'chunked' ]
		ifFalse: [
				headers removeKey: 'Transfer-Encoding' ifAbsent: [ ].
				entity := entity asByteArrayEntity ].
	headers
		at: 'Content-Encoding' put: 'br';
		clearContentType;
		clearContentLength.
	aResponse entity: entity.
	entity contentLength ifNil: [ headers clearContentLength ].
	self weakenTagIn: headers
]

{ #category : 'initialization' }
BrotliDelegate >> setDelegate: aDelegate [

	delegate := aDelegate
]

{ #category : 'private' }
BrotliDelegate >> weakenTagIn: headers [
	"A strong tag promises the same bytes, but these bytes are other ones (RFC 9110, section 8.8.1)."

	headers at: 'ETag' ifPresent: [ :tag | (tag beginsWith: 'W/') ifFalse: [ headers at: 'ETag' put: 'W/' , tag ] ]
]

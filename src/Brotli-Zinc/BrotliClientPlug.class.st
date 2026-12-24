"
I make a `ZnClient` ask for Brotli and open the answer. Zinc is not changed: I use the options that each client has.

	client := ZnClient new.
	plug := BrotliClientPlug insertInto: client.
	client get: 'https://pharo.org/'.
	plug remove.

After `beBinary` the contents are always bytes, as with `ZnClient>>beBinary`. After `beStreaming` the contents are a stream of the opened bytes, and they are read while you read the stream.

The client asks for Brotli only while it can also read it. Someone else can replace the reader of the client, for example with `ZnClient>>beBinary`, or use `streaming: true`. Then the request does not name `br`.
"
Class {
	#name : 'BrotliClientPlug',
	#superclass : 'Object',
	#instVars : [
		'client',
		'reader',
		'earlierReader',
		'contentReader',
		'earlierContentReader',
		'hook',
		'earlierHook',
		'encoding',
		'earlierEncoding'
	],
	#category : 'Brotli-Zinc',
	#package : 'Brotli-Zinc'
}

{ #category : 'instance creation' }
BrotliClientPlug class >> insertInto: aClient [

	^ self new
		  setClient: aClient;
		  insert;
		  yourself
]

{ #category : 'plugging' }
BrotliClientPlug >> beBinary [

	self readWith: [ :stream | BrotliResponse readBinaryFrom: stream ] contentReader: earlierContentReader
]

{ #category : 'plugging' }
BrotliClientPlug >> beStreaming [
	"Read a stream to its end before the next request."

	self
		readWith: [ :stream | BrotliResponse readStreamingFrom: stream ]
		contentReader: [ :entity | entity ifNotNil: [ entity stream ] ]
]

{ #category : 'plugging' }
BrotliClientPlug >> insert [

	earlierReader := client reader.
	earlierContentReader := client contentReader.
	earlierHook := client prepareRequestHook.
	client prepareRequest: hook.
	self readWith: [ :stream | BrotliResponse readFrom: stream ] contentReader: earlierContentReader
]

{ #category : 'testing' }
BrotliClientPlug >> isReading [

	^ client reader == reader and: [ client streaming not ]
]

{ #category : 'private' }
BrotliClientPlug >> prepare: aRequest [
	"The client uses a request again for the next one, so what I wrote last time can still be there. A part of a Brotli file cannot be opened, so I do not ask for one."

	earlierHook ifNotNil: [ :block | block value: aRequest ].
	self takeBackEncodingFrom: aRequest.
	(self isReading and: [ (aRequest headers includesKey: 'Range') not ]) ifTrue: [ self putEncodingIn: aRequest ]
]

{ #category : 'private' }
BrotliClientPlug >> putEncodingIn: aRequest [

	earlierEncoding := aRequest headers at: 'Accept-Encoding' ifAbsent: [ nil ].
	encoding := earlierEncoding ifNil: [ 'br, gzip' ] ifNotNil: [
			            #( 'br' ) , (earlierEncoding isString
				             ifTrue: [ { earlierEncoding } ]
				             ifFalse: [ earlierEncoding ]) joinUsing: ', ' ].
	aRequest headers at: 'Accept-Encoding' put: encoding
]

{ #category : 'private' }
BrotliClientPlug >> readWith: aBlock contentReader: anotherBlock [

	reader := aBlock.
	contentReader := anotherBlock.
	client
		reader: reader;
		contentReader: contentReader
]

{ #category : 'plugging' }
BrotliClientPlug >> remove [
	"Give the client back what it had before. What someone else changed after me stays."

	self takeBackEncodingFrom: client request.
	self isReading ifTrue: [ client reader: earlierReader ].
	client contentReader == contentReader ifTrue: [ client contentReader: earlierContentReader ].
	client prepareRequestHook == hook ifTrue: [ client prepareRequest: earlierHook ]
]

{ #category : 'initialization' }
BrotliClientPlug >> setClient: aClient [

	client := aClient.
	hook := [ :request | self prepare: request ]
]

{ #category : 'private' }
BrotliClientPlug >> takeBackEncodingFrom: aRequest [

	| headers |
	headers := aRequest headers.
	(encoding isNotNil and: [ (headers at: 'Accept-Encoding' ifAbsent: [ nil ]) = encoding ]) ifFalse: [ ^ self ].
	earlierEncoding ifNil: [ headers removeKey: 'Accept-Encoding' ] ifNotNil: [ headers at: 'Accept-Encoding' put: earlierEncoding ]
]

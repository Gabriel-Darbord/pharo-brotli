"
I am an HTTP response that can open a body in Brotli. `BrotliClientPlug` makes a `ZnClient` read its responses with me.

	response := ZnResponse ok: (ZnEntity bytes: (Brotli compress: 'A long page' utf8Encoded)).
	response headers at: 'Content-Encoding' put: 'br'.
	bytes := ByteArray streamContents: [ :stream | response writeOn: stream ].
	(BrotliResponse readFrom: bytes readStream) contents utf8Decoded
"
Class {
	#name : 'BrotliResponse',
	#superclass : 'ZnResponse',
	#category : 'Brotli-Zinc',
	#package : 'Brotli-Zinc'
}

{ #category : 'private' }
BrotliResponse >> entityReaderOn: aStream [

	^ BrotliEntityReader new
		  headers: self headers;
		  stream: aStream;
		  allowReadingUpToEnd;
		  yourself
]

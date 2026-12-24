"
I am an HTTP response that can open a body in Brotli. `BrotliClientPlug` makes a `ZnClient` read its responses with me.

	BrotliResponse readFrom: aBinaryStream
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

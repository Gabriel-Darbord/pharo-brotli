"
I am the body of an HTTP message, and I write another body in Brotli.

I do not know my length before I am written, so the message must have `Transfer-Encoding: chunked`.

When the other body sends `flush` to its stream, the bytes so far go to the other side at once, and can be read there.

I am a `ZnStreamingEntity` because I can be written only once if my body is one. Zinc asks each direct subclass of `ZnEntity` what types it reads, and I read none.
"
Class {
	#name : 'BrotliEntity',
	#superclass : 'ZnStreamingEntity',
	#instVars : [
		'entity',
		'level'
	],
	#category : 'Brotli-Zinc',
	#package : 'Brotli-Zinc'
}

{ #category : 'instance creation' }
BrotliEntity class >> on: anEntity level: anInteger [

	^ (self type: anEntity contentType)
		  setEntity: anEntity level: anInteger;
		  yourself
]

{ #category : 'converting' }
BrotliEntity >> asByteArrayEntity [

	| bytes |
	bytes := ByteArray streamContents: [ :output | self writeOn: output ].
	^ (ZnByteArrayEntity type: contentType length: bytes size)
		  bytes: bytes;
		  yourself
]

{ #category : 'initialization' }
BrotliEntity >> close [

	entity close
]

{ #category : 'initialization' }
BrotliEntity >> setEntity: anEntity level: anInteger [

	entity := anEntity.
	level := anInteger
]

{ #category : 'writing' }
BrotliEntity >> writeOn: aStream [

	| brotli |
	brotli := BrotliWriteStream on: aStream level: level.
	entity writeOn: brotli.
	brotli finish
]

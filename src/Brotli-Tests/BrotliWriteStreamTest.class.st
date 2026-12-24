Class {
	#name : 'BrotliWriteStreamTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'tests' }
BrotliWriteStreamTest >> testClose [
	"The other stream is closed too."

	| file |
	file := FileSystem memory / 'data.br'.
	(BrotliWriteStream on: file binaryWriteStream)
		nextPutAll: #[ 1 2 3 ];
		close.
	self assert: (Brotli decompress: file binaryReadStream upToEnd) equals: #[ 1 2 3 ]
]

{ #category : 'tests' }
BrotliWriteStreamTest >> testFlush [
	"After a flush, a reader can give all bytes. Without new bytes it writes nothing."

	| connection stream reader |
	connection := BrotliTestConnection new.
	stream := BrotliWriteStream on: connection.
	reader := BrotliReadStream on: connection pieceSize: 1.
	#( 'one' 'two, and one' '3' ) do: [ :each |
			stream
				nextPutAll: each asByteArray;
				flush.
			self assert: (reader next: each size) asString equals: each ].
	[ connection isEmpty ] whileFalse: [ connection readInto: (ByteArray new: 1) startingAt: 1 count: 1 ].
	stream flush.
	self assertEmpty: connection.
	stream finish.
	self deny: connection isEmpty
]

{ #category : 'tests' }
BrotliWriteStreamTest >> testManyBytes [
	"More than one meta-block, byte by byte."

	| packed bytes |
	bytes := (1 to: 600000) collect: [ :each | each * each // 1000 \\ 256 ] as: ByteArray.
	packed := ByteArray streamContents: [ :output |
			          | stream |
			          stream := BrotliWriteStream on: output.
			          bytes do: [ :each | stream nextPut: each ].
			          stream finish ].
	self assert: (Brotli decompress: packed) equals: bytes
]

{ #category : 'tests' }
BrotliWriteStreamTest >> testNothingAfterFinish [
	"Bytes after the end are an error. The data that is there stays right."

	| packed |
	packed := ByteArray streamContents: [ :bytes |
			          | stream |
			          stream := BrotliWriteStream on: bytes.
			          stream
				          nextPutAll: #[ 1 2 3 ];
				          finish.
			          {
				          [ stream nextPut: 4 ].
				          [ stream nextPutAll: #[ 4 5 6 ] ].
				          [ stream next: 1 putAll: #[ 4 5 6 ] startingAt: 2 ] } do: [ :block |
					          self
						          should: block
						          raise: Error
						          whoseDescriptionIncludes: 'after the end'
						          description: 'the bytes would be lost' ].
			          stream
				          flush;
				          finish ].
	self assert: (Brotli decompress: packed) equals: #[ 1 2 3 ]
]

{ #category : 'tests' }
BrotliWriteStreamTest >> testPieces [

	| packed |
	packed := ByteArray streamContents: [ :bytes |
			          | stream |
			          stream := BrotliWriteStream on: bytes.
			          self assert: (stream nextPut: 1) equals: 1.
			          self assert: (stream nextPutAll: #[ 2 3 ]) equals: #[ 2 3 ].
			          stream
				          next: 2 putAll: #[ 9 4 5 9 ] startingAt: 2;
				          finish;
				          finish ].
	self assert: (Brotli decompress: packed) equals: #[ 1 2 3 4 5 ]
]

Class {
	#name : 'BrotliBitWriterTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'tests' }
BrotliBitWriterTest >> testBytes [

	| writer |
	writer := BrotliBitWriter new.
	writer
		write: 1 width: 1;
		fillByte;
		writeBytes: #[ 1 2 3 4 5 ] from: 2 to: 4.
	self assert: writer contents equals: #[ 1 2 3 4 ]
]

{ #category : 'tests' }
BrotliBitWriterTest >> testFlush [

	| writer |
	writer := BrotliBitWriter new.
	writer write: 16r3FF width: 10.
	self assert: (ByteArray streamContents: [ :stream | writer flushTo: stream ]) equals: #[ 255 ].
	writer write: 0 width: 6.
	self assert: writer contents equals: #[ 3 ]
]

{ #category : 'tests' }
BrotliBitWriterTest >> testGrows [

	| writer bytes |
	writer := BrotliBitWriter new.
	bytes := (1 to: 5000) collect: [ :each | each \\ 251 ] as: ByteArray.
	writer writeBytes: bytes from: 1 to: 5000.
	5000 timesRepeat: [ writer write: 170 width: 8 ].
	self assert: writer contents equals: bytes , (ByteArray new: 5000 withAll: 170)
]

{ #category : 'tests' }
BrotliBitWriterTest >> testNumbers [

	| writer |
	writer := BrotliBitWriter new.
	writer
		write: 1 width: 1;
		write: 2r101 width: 3.
	self assert: writer bitPosition equals: 4.
	writer write: 16rFFFFFFFF width: 32.
	self assert: writer contents equals: #[ 16rFB 16rFF 16rFF 16rFF 16r0F ]
]

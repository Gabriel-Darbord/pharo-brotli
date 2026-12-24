"
I put numbers of any width into bytes, bit by bit, the lowest bit first.

	BrotliBitWriter new
		write: 1 width: 1;
		write: 2r101 width: 3;
		contents. ""#[ 2r1011 ]""

The whole bytes are in `buffer`, up to `position`. The bits that do not fill a byte yet are in `bits`.
"
Class {
	#name : 'BrotliBitWriter',
	#superclass : 'Object',
	#instVars : [
		'buffer',
		'position',
		'bits',
		'bitCount'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliBitWriter >> bitPosition [

	^ position * 8 + bitCount
]

{ #category : 'accessing' }
BrotliBitWriter >> contents [
	"The bytes so far. The last one is filled with zeros."

	self fillByte.
	^ buffer copyFrom: 1 to: position
]

{ #category : 'writing' }
BrotliBitWriter >> fillByte [
	"Write zeros until the next whole byte."

	bitCount := bitCount + (0 - bitCount bitAnd: 7).
	self writeWholeBytes
]

{ #category : 'accessing' }
BrotliBitWriter >> flushTo: aBinaryStream [
	"Give the whole bytes to the stream and forget them."

	self writeWholeBytes.
	aBinaryStream next: position putAll: buffer startingAt: 1.
	position := 0
]

{ #category : 'writing' }
BrotliBitWriter >> goBackTo: aMark [
	"Forget what was written after the mark."

	position := aMark at: 1.
	bits := aMark at: 2.
	bitCount := aMark at: 3
]

{ #category : 'private' }
BrotliBitWriter >> grow: count [
	"Make room for so many bytes more."

	| larger |
	larger := ByteArray new: (buffer size * 2 max: position + count).
	larger
		replaceFrom: 1
		to: position
		with: buffer
		startingAt: 1.
	buffer := larger
]

{ #category : 'initialization' }
BrotliBitWriter >> initialize [

	super initialize.
	buffer := ByteArray new: 1024.
	position := 0.
	bits := 0.
	bitCount := 0
]

{ #category : 'accessing' }
BrotliBitWriter >> isAtWholeByte [

	^ (bitCount bitAnd: 7) = 0
]

{ #category : 'accessing' }
BrotliBitWriter >> mark [
	"Where I am, for `goBackTo:`. It is good until the next `flushTo:`."

	^ {
		  position.
		  bits.
		  bitCount }
]

{ #category : 'accessing' }
BrotliBitWriter >> widthSince: aMark [
	"How many bits were written after the mark."

	^ self bitPosition - ((aMark at: 1) * 8) - (aMark at: 3)
]

{ #category : 'writing' }
BrotliBitWriter >> write: value width: width [
	"Write the lowest bits of a number, at most 32 of them. The number must not have more bits."

	bits := bits + (value bitShift: bitCount).
	bitCount := bitCount + width.
	bitCount >= 24 ifTrue: [ self writeWholeBytes ]
]

{ #category : 'writing' }
BrotliBitWriter >> writeBytes: aByteArray from: start to: end [
	"Only after fillByte."

	| count |
	count := end - start + 1.
	position + count > buffer size ifTrue: [ self grow: count ].
	buffer
		replaceFrom: position + 1
		to: position + count
		with: aByteArray
		startingAt: start.
	position := position + count
]

{ #category : 'writing' }
BrotliBitWriter >> writeCount: count [
	"A number from 1 to 256. The 1 is one bit only (RFC 7932, section 9.2)."

	| width |
	count = 1 ifTrue: [ ^ self write: 0 width: 1 ].
	width := (count - 1) highBit - 1.
	self
		write: 1 width: 1;
		write: width width: 3;
		write: count - 1 - (1 bitShift: width) width: width
]

{ #category : 'private' }
BrotliBitWriter >> writeWholeBytes [

	position + 8 > buffer size ifTrue: [ self grow: 8 ].
	[ bitCount >= 8 ] whileTrue: [
			position := position + 1.
			buffer at: position put: (bits bitAnd: 255).
			bits := bits bitShift: -8.
			bitCount := bitCount - 8 ]
]

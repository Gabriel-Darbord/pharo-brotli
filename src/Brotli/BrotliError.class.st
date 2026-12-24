"
I say that compressed data is wrong, and where.

`position` is the number of whole bytes before the place, and `bitPosition` the number of bits. The place is where the reader was when it saw the mistake. The byte that was damaged can be earlier.

	[ Brotli decompress: #[ 16r91 0 ] ]
		on: BrotliError
		do: [ :error | error position ]

My subclasses tell two cases apart: the data ends too early, or the result is larger than allowed.
"
Class {
	#name : 'BrotliError',
	#superclass : 'Error',
	#instVars : [
		'bitPosition'
	],
	#category : 'Brotli-Base',
	#package : 'Brotli',
	#tag : 'Base'
}

{ #category : 'signaling' }
BrotliError class >> signal: aString atBit: anInteger [

	^ self new
		  bitPosition: anInteger;
		  signal: aString
]

{ #category : 'accessing' }
BrotliError >> bitPosition [
	"The number of bits before the place of the mistake."

	^ bitPosition
]

{ #category : 'accessing' }
BrotliError >> bitPosition: anInteger [

	bitPosition := anInteger
]

{ #category : 'accessing' }
BrotliError >> description [

	^ bitPosition ifNil: [ super description ] ifNotNil: [
			  '{1} (byte {2}, bit {3})' format: {
					  self messageText.
					  self position.
					  (bitPosition \\ 8) } ]
]

{ #category : 'accessing' }
BrotliError >> position [
	"The number of whole bytes before the place of the mistake."

	^ bitPosition // 8
]

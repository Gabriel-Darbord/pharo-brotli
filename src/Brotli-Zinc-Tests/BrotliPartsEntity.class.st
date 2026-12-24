"
I am a body that a block writes, for the tests.
"
Class {
	#name : 'BrotliPartsEntity',
	#superclass : 'ZnStreamingEntity',
	#instVars : [
		'block'
	],
	#category : 'Brotli-Zinc-Tests',
	#package : 'Brotli-Zinc-Tests'
}

{ #category : 'accessing' }
BrotliPartsEntity >> block: aBlock [

	block := aBlock
]

{ #category : 'writing' }
BrotliPartsEntity >> writeOn: aStream [

	block value: aStream
]

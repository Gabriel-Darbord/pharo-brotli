"
I am the fastest matcher. I look at one place only, the last one with the same hash, and take what is there. Where I find nothing for a long time, I look at fewer and fewer places.
"
Class {
	#name : 'BrotliFastMatcher',
	#superclass : 'BrotliMatcher',
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'matching' }
BrotliFastMatcher >> findFrom: start to: end [

	| position literals misses limit |
	commands begin.
	(start = prefixSize and: [ start > 0 ]) ifTrue: [ self rememberPrefix ].
	position := literals := start.
	misses := 32.
	limit := end - 4.
	[ position <= limit ] whileTrue: [
			| word slot place first length |
			word := buffer uint32AtOffset: position.
			slot := (word * 16r9E3779B bitShift: -14) bitAnd: 65535.
			first := self firstPlaceFor: position.
			place := position - commands last.
			(place >= first and: [ (buffer uint32AtOffset: place) = word ]) ifFalse: [ place := table at: slot + 1 ].
			table at: slot + 1 put: position.
			length := (place >= first and: [ place < position and: [ (buffer uint32AtOffset: place) = word ] ])
				          ifTrue: [ self lengthAt: place and: position upTo: end - position ]
				          ifFalse: [ 0 ].
			length > 3
				ifTrue: [
						| before |
						before := self sameBefore: place and: position upTo: (position - literals min: place - first).
						commands insert: position - before - literals copy: length + before distance: position - place.
						position := position + length.
						literals := position.
						misses := 32.
						position <= limit ifTrue: [ self rememberPlace: position - 2 ] ]
				ifFalse: [
						position := position + (misses bitShift: -5).
						misses := misses + 1 ] ].
	literals < end ifTrue: [ commands insert: end - literals ]
]

{ #category : 'initialization' }
BrotliFastMatcher >> initialize [

	super initialize.
	table := WordArray new: 65536
]

{ #category : 'private' }
BrotliFastMatcher >> rememberPlace: position [

	table at: (((buffer uint32AtOffset: position) * 16r9E3779B bitShift: -14) bitAnd: 65535) + 1 put: position
]

{ #category : 'private' }
BrotliFastMatcher >> rememberPrefix [

	0 to: prefixSize - 4 do: [ :place | self rememberPlace: place ]
]

{ #category : 'private' }
BrotliFastMatcher >> sameBefore: place and: position upTo: limit [
	"How many bytes before both places are the same. The places that were left out can belong to the copy too, but it cannot go from the dictionary of the user into the data."

	| count most |
	most := place < prefixSize
		        ifTrue: [ limit ]
		        ifFalse: [ limit min: place - prefixSize ].
	count := 0.
	[ count < most and: [ (buffer at: place - count) = (buffer at: position - count) ] ] whileTrue: [ count := count + 1 ].
	^ count
]

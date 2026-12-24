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
	position := literals := start.
	misses := 32.
	limit := end - 4.
	[ position <= limit ] whileTrue: [
			| word slot place first |
			word := buffer uint32AtOffset: position.
			slot := (word * 16r9E3779B bitShift: -14) bitAnd: 65535.
			first := self firstPlaceFor: position.
			place := position - commands last.
			(place >= first and: [ (buffer uint32AtOffset: place) = word ]) ifFalse: [ place := table at: slot + 1 ].
			table at: slot + 1 put: position.
			(place >= first and: [ place < position and: [ (buffer uint32AtOffset: place) = word ] ])
				ifTrue: [
						| length before |
						length := self lengthAt: place and: position upTo: end - position.
						"The places that were left out can belong to the copy too."
						before := 0.
						[
						position - before > literals and: [
							place - before > first and: [ (buffer at: place - before) = (buffer at: position - before) ] ] ] whileTrue: [
							before := before + 1 ].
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

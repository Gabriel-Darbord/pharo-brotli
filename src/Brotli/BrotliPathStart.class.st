"
I am a place where a command can begin, for `BrotliOptimalMatcher`.

- `position`: how many bytes of the meta-block are before me.
- `saving`: what the commands before me cost, minus what the same bytes would cost as literals. A lower number is a better start.
- `distances`: what the first ten codes for distances stand for: the last four, and numbers near the last one. It is 0 if the code cannot be used. The codes for numbers near the one before it are left out, because they save next to nothing and need much time.
"
Class {
	#name : 'BrotliPathStart',
	#superclass : 'Object',
	#instVars : [
		'position',
		'saving',
		'distances'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliPathStart >> distances [

	^ distances
]

{ #category : 'initialization' }
BrotliPathStart >> initialize [

	super initialize.
	distances := Array new: 10 withAll: 0
]

{ #category : 'accessing' }
BrotliPathStart >> position [

	^ position
]

{ #category : 'accessing' }
BrotliPathStart >> saving [

	^ saving
]

{ #category : 'initialization' }
BrotliPathStart >> setLast: last second: second third: third fourth: fourth [
	"The order of the codes is in RFC 7932, section 4."

	distances
		at: 1 put: last;
		at: 2 put: second;
		at: 3 put: third;
		at: 4 put: fourth.
	1 to: 3 do: [ :difference |
			distances
				at: difference * 2 + 3 put: (last - difference max: 0);
				at: difference * 2 + 4 put: last + difference ]
]

{ #category : 'initialization' }
BrotliPathStart >> setPosition: anInteger saving: aNumber [

	position := anInteger.
	saving := aNumber
]

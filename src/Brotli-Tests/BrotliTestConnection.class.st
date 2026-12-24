"
I am a connection between a writer and a reader in the same process. What one side writes, the other side can read.

A real connection waits when there is not enough to read. I signal an error instead. So a test can show that a reader asks for no byte that it does not need yet.
"
Class {
	#name : 'BrotliTestConnection',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'readCount',
		'closed'
	],
	#category : 'Brotli-Tests-Resources',
	#package : 'Brotli-Tests',
	#tag : 'Resources'
}

{ #category : 'closing' }
BrotliTestConnection >> close [

	closed := true
]

{ #category : 'closing' }
BrotliTestConnection >> closed [

	^ closed
]

{ #category : 'writing' }
BrotliTestConnection >> flush [

	
]

{ #category : 'initialization' }
BrotliTestConnection >> initialize [

	super initialize.
	bytes := OrderedCollection new.
	readCount := 0.
	closed := false
]

{ #category : 'accessing' }
BrotliTestConnection >> isEmpty [

	^ bytes isEmpty
]

{ #category : 'writing' }
BrotliTestConnection >> next: count putAll: aByteArray startingAt: start [

	bytes addAll: (aByteArray copyFrom: start to: start + count - 1)
]

{ #category : 'writing' }
BrotliTestConnection >> nextPutAll: aByteArray [

	bytes addAll: aByteArray
]

{ #category : 'accessing' }
BrotliTestConnection >> readCount [

	^ readCount
]

{ #category : 'reading' }
BrotliTestConnection >> readInto: aCollection startingAt: start count: count [

	count > bytes size ifTrue: [ self error: 'This would wait for the other side' ].
	start to: start + count - 1 do: [ :index | aCollection at: index put: bytes removeFirst ].
	readCount := readCount + count.
	^ count
]

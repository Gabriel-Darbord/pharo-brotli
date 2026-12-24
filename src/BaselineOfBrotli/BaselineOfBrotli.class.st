"
I load Brotli for Pharo.

	Metacello new
		baseline: 'Brotli';
		repository: 'github://Gabriel-Darbord/pharo-brotli:main/src';
		load

The group `default` holds the library. The group `tests` adds its tests. The group `all` holds everything, also the classes that compare Pharo with the reference implementation.
"
Class {
	#name : 'BaselineOfBrotli',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfBrotli',
	#package : 'BaselineOfBrotli'
}

{ #category : 'baselines' }
BaselineOfBrotli >> baseline: spec [

	<baseline>
	spec for: #common do: [
			spec
				package: 'Brotli';
				package: 'Brotli-Tests' with: [ spec requires: #( 'Brotli' ) ];
				package: 'Brotli-Checks' with: [ spec requires: #( 'Brotli' ) ].
			spec
				group: 'default' with: #( 'Brotli' );
				group: 'tests' with: #( 'Brotli-Tests' );
				group: 'all' with: #( 'default' 'tests' 'Brotli-Checks' ) ]
]

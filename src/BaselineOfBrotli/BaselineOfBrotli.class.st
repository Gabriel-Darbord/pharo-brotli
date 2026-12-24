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
	"`core` needs only the kernel of Pharo. The other packages use Zinc and the inspector, which each Pharo image has."

	<baseline>
	spec for: #common do: [
			spec
				package: 'Brotli';
				package: 'Brotli-Zinc' with: [ spec requires: #( 'Brotli' ) ];
				package: 'Brotli-Inspector' with: [ spec requires: #( 'Brotli' ) ];
				package: 'Brotli-Tests' with: [ spec requires: #( 'Brotli' ) ];
				package: 'Brotli-Zinc-Tests' with: [ spec requires: #( 'Brotli-Zinc' ) ];
				package: 'Brotli-Inspector-Tests' with: [ spec requires: #( 'Brotli-Inspector' ) ];
				package: 'Brotli-Checks' with: [ spec requires: #( 'Brotli-Zinc' ) ].
			spec
				group: 'core' with: #( 'Brotli' );
				group: 'default' with: #( 'core' 'Brotli-Zinc' 'Brotli-Inspector' );
				group: 'tests' with: #( 'Brotli-Tests' 'Brotli-Zinc-Tests' 'Brotli-Inspector-Tests' );
				group: 'all' with: #( 'default' 'tests' 'Brotli-Checks' ) ]
]

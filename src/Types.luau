--!strict
export type Target = CFrame | Vector3 | Instance
export type Params = { [string]: any }
export type Options = { [string]: any }
export type Style = string | Enum.EasingStyle
export type Direction = string | Enum.EasingDirection
export type Color = Color3 | ColorSequence

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, callback: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, callback: (T...) -> ()) -> Connection,
	Wait: (self: Signal<T...>) -> T...,
	Fire: (self: Signal<T...>, T...) -> (),
	Destroy: (self: Signal<T...>) -> (),
}

export type MotionHandle = {
	stop: (self: MotionHandle) -> (),
	set: (self: MotionHandle, key: string, value: any) -> (),
	isActive: (self: MotionHandle) -> boolean,
}

export type ShakeHandle = {
	stop: (self: ShakeHandle, fadeOut: number?) -> (),
}

export type BarsHandle = {
	hide: (self: BarsHandle, time: number?) -> (),
}

export type Curve = {
	length: number,
	position: (self: Curve, alpha: number) -> Vector3,
	cframe: (self: Curve, alpha: number, up: Vector3?) -> CFrame,
}

export type SpawnOptions = {
	follow: (boolean | BasePart)?,
	scale: number?,
	offset: (Vector3 | CFrame)?,
	ground: boolean?,
	lifetime: number?,
	amount: number?,
	play: boolean?,
	parent: Instance?,
}

export type LightOptions = {
	color: Color3?,
	accent: boolean?,
	brightness: number?,
	range: number?,
	fadeIn: number?,
	time: number?,
	fadeOut: number?,
	shadows: boolean?,
}

export type HighlightOptions = {
	color: Color3?,
	accent: boolean?,
	outline: Color3?,
	fill: number?,
	outlineTransparency: number?,
	onTop: boolean?,
	fadeIn: number?,
	time: number?,
	fadeOut: number?,
}

export type CrackOptions = {
	size: number?,
	start: number?,
	grow: number?,
	time: number?,
	fadeIn: number?,
	fadeOut: number?,
	color: Color3?,
	accent: boolean?,
	rotate: boolean?,
	transparency: number?,
	lift: number?,
	zIndex: number?,
}

export type ShockwaveOptions = {
	size: number?,
	from: number?,
	time: number?,
	count: number?,
	gap: number?,
	texture: any?,
	color: Color3?,
	accent: boolean?,
	style: Style?,
	transparency: number?,
	lift: number?,
	zIndex: number?,
}

export type Range = number | { number } | NumberRange

export type RocksOptions = {
	at: Target?,
	count: number?,
	radius: number?,
	size: Range?,
	tilt: number?,
	layers: number?,
	rise: number?,
	time: number?,
	sink: number?,
	stagger: number?,
	depth: number?,
	template: (string | Instance)?,
	material: Enum.Material?,
	color: Color3?,
}

export type DebrisOptions = {
	at: Target?,
	count: number?,
	size: Range?,
	speed: Range?,
	spread: number?,
	direction: Vector3?,
	time: number?,
	fade: number?,
	collide: boolean?,
	material: Enum.Material?,
	color: Color3?,
}

export type BubbleOptions = {
	size: number?,
	from: number?,
	time: number?,
	color: Color3?,
	accent: boolean?,
	material: Enum.Material?,
	mesh: (string | Instance)?,
	style: Style?,
	direction: Direction?,
	transparency: number?,
}

export type AttachOptions = {
	offset: (Vector3 | CFrame)?,
	direction: Vector3?,
	adornee: Instance?,
	scale: number?,
	amount: number?,
	lifetime: number?,
	play: boolean?,
}

export type HitstopOptions = {
	speed: number?,
}

export type ScreenOptions = {
	fadeIn: number?,
	time: number?,
	fadeOut: number?,
	[string]: any,
}

export type Context = {
	name: string,
	player: Player?,
	character: Instance?,
	humanoid: Humanoid?,
	root: BasePart?,
	params: Params,
	owner: boolean,
	latency: number,
	detail: number,
	persist: boolean,
	started: number,

	isAlive: (self: Context) -> boolean,
	add: <T>(self: Context, item: T, cleaner: ((T) -> ())?) -> T,
	linger: (self: Context, seconds: number) -> (),
	finish: (self: Context) -> (),

	origin: (self: Context) -> CFrame,
	at: (self: Context, offset: (CFrame | Vector3)?) -> CFrame,
	ground: (self: Context, position: Vector3?, depth: number?) -> CFrame,
	orbit: (self: Context, distance: number, height: number?, angle: number?) -> CFrame,

	asset: (self: Context, name: string | Instance) -> Instance,
	accent: (self: Context) -> Color?,
	spawn: (self: Context, asset: string | Instance, at: Target?, options: SpawnOptions?) -> Instance,
	play: (self: Context, target: Instance, amount: number?) -> number,
	burst: (self: Context, target: Instance, count: number?) -> (),
	start: (self: Context, target: Instance) -> (),
	stop: (self: Context, target: Instance) -> (),
	fadeOut: (self: Context, target: Instance, time: number?) -> (),
	remove: (self: Context, target: Instance, after: number?) -> (),
	sound: (self: Context, sound: string | number | Sound, parent: Instance?, properties: Options?) -> any,
	attach: (self: Context, asset: string | Instance, part: BasePart?, options: AttachOptions?) -> { Instance },
	mark: (self: Context, texture: any?, at: Target?, direction: Vector3?, options: CrackOptions?) -> BasePart?,
	hitstop: (self: Context, duration: number, targets: { Instance }?, options: HitstopOptions?) -> () -> (),
	animation: (self: Context, animation: Animation | string | number, properties: Options?) -> AnimationTrack?,
	timeScale: (self: Context, target: Instance?, value: number, time: number?, style: Style?, direction: Direction?) -> (),
	recolor: (self: Context, target: Instance, color: Color) -> (),
	light: (self: Context, at: Target?, options: LightOptions?) -> BasePart,
	highlight: (self: Context, target: Instance?, options: HighlightOptions?) -> Highlight?,
	texture: (self: Context, source: any) -> string,

	crack: (self: Context, texture: any?, at: Target?, options: CrackOptions?) -> BasePart,
	shockwave: (self: Context, at: Target?, options: ShockwaveOptions?) -> BasePart?,
	rocks: (self: Context, options: RocksOptions?) -> { BasePart },
	debris: (self: Context, options: DebrisOptions?) -> { BasePart },
	bubble: (self: Context, at: Target?, options: BubbleOptions?) -> BasePart,

	wait: (self: Context, what: any?) -> any,
	tween: (self: Context, instance: Instance, time: number, goals: Options, style: Style?, direction: Direction?, delay: number?) -> any,
	delay: (self: Context, seconds: number, callback: (...any) -> (), ...any) -> thread,
	run: (self: Context, callback: (...any) -> (), ...any) -> thread,
	loop: (self: Context, duration: number?, callback: (alpha: number, elapsed: number, dt: number) -> boolean?, done: (() -> ())?) -> RBXScriptConnection,
	every: (self: Context, interval: number, duration: number?, callback: (index: number) -> boolean?) -> thread,

	bob: (self: Context, target: Instance, options: Options?) -> MotionHandle?,
	spin: (self: Context, target: Instance, options: Options?) -> MotionHandle?,
	jitter: (self: Context, target: Instance, options: Options?) -> MotionHandle?,
	path: (self: Context, target: Instance, options: Options?) -> MotionHandle?,
	spring: (self: Context, target: Instance, follow: Target, options: Options?) -> MotionHandle?,
	rainbow: (self: Context, target: Instance, options: Options?) -> MotionHandle?,
	audio: (self: Context, target: Instance, sound: Sound?, options: Options?) -> MotionHandle?,
	curve: (self: Context, target: Instance, points: { any }, time: number, options: Options?) -> Curve,

	canUseCamera: (self: Context) -> boolean,
	canUseScreen: (self: Context) -> boolean,
	canShake: (self: Context) -> boolean,
	shake: (self: Context, power: number | string, duration: number?, roughness: number?) -> ShakeHandle?,
	rumble: (self: Context, power: number | string, roughness: number?) -> ShakeHandle?,
	camera: (self: Context, target: Target, time: number?, style: Style?, direction: Direction?) -> Tween?,
	lookAt: (self: Context, target: Target, from: Target?, time: number?, style: Style?, direction: Direction?) -> Tween?,
	follow: (self: Context, callback: (dt: number) -> CFrame?) -> (() -> ())?,
	fov: (self: Context, value: number, time: number?, style: Style?, direction: Direction?) -> Tween?,
	releaseCamera: (self: Context, time: number?) -> (),

	flash: (self: Context, options: ScreenOptions?) -> Instance?,
	tint: (self: Context, color: Color3, options: ScreenOptions?) -> Instance?,
	blur: (self: Context, size: number, options: ScreenOptions?) -> Instance?,
	impact: (self: Context, targets: { Instance }?, options: ScreenOptions?) -> thread?,
	bars: (self: Context, options: ScreenOptions?) -> BarsHandle?,
	vignette: (self: Context, color: Color3?, options: ScreenOptions?) -> ScreenGui?,
}

export type Definition = {
	name: string?,
	play: (fx: Context, params: Params) -> (),
	stop: ((fx: Context, params: Params) -> ())?,
	finish: ((fx: Context, params: Params) -> ())?,
	finishTime: number?,
	replicate: boolean?,
	cooldown: number?,
	limit: number?,
	range: number?,
	maxDuration: number?,
	maxDelay: number?,
	release: number?,
	camera: ("owner" | "all" | false)?,
	screen: ("owner" | "all" | false)?,
	shake: ("all" | false)?,
	assets: (Instance | string)?,
	allowCharacter: boolean?,
	detail: boolean?,
	validate: ((player: Player, params: Params) -> boolean?)?,
	server: ((player: Player, params: Params) -> ())?,
}

export type Handle = {
	name: string,
	player: Player?,
	params: Params,
	owner: boolean,
	started: number,
	context: Context,
	Finished: Signal<()>,
	stop: (self: Handle) -> (),
	finish: (self: Handle) -> (),
	wait: (self: Handle) -> (),
	isPlaying: (self: Handle) -> boolean,
}

export type StartOptions = {
	effects: Instance?,
	assets: Instance?,
	motion: boolean?,
	maxDelay: number?,
	maxActive: number?,
	poolSize: number?,
	color: ((player: Player?, params: Params, name: string) -> Color?)?,
	shake: (() -> (boolean | number)?)?,
	amount: (() -> number?)?,
	visible: ((player: Player?, params: Params, name: string, owner: boolean) -> boolean?)?,
	soundGroup: ((sound: Sound, name: string) -> SoundGroup?)?,
	camera: ((player: Player?, params: Params, name: string, owner: boolean) -> boolean?)?,
	sound: ((name: string, parent: Instance, effect: string, properties: Options?) -> any)?,
	animation: ((name: string, effect: string) -> (Animation | string | number | { id: string | number, priority: Enum.AnimationPriority?, looped: boolean? })?)?,
}

return {}

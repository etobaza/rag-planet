--!strict

export type Layer = "World" | "Hud" | "Modal" | "Overlay"
export type Tone = "Info" | "Good" | "Bad"

export type Toast = {
	Id: number,
	Text: string,
	Tone: Tone,
	Icon: string,
	Expires: number,
}

export type Context = {
	Name: string,
	Controllers: { [string]: any },
	IsOpen: () -> boolean,
	Progress: () -> number,
	Size: () -> Vector2,
	Scale: () -> number,
	Open: (name: string) -> (),
	Close: (name: string) -> (),
	Data: (path: { string | number }) -> () -> any,
	Modal: () -> string?,
}

export type Screen = {
	Layer: Layer,
	StartsOpen: boolean?,
	Insets: Enum.ScreenInsets?,
	Order: number?,
	Render: (context: Context) -> GuiObject,
}

return {}

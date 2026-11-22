--!strict

export type Layer = "Hud" | "Modal" | "Overlay"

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
}

export type Screen = {
	Layer: Layer,
	StartsOpen: boolean?,
	Insets: Enum.ScreenInsets?,
	Render: (context: Context) -> GuiObject,
}

return {}

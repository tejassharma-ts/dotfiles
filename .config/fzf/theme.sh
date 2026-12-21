# Rosé Pine (main) colors for fzf, matched to kitty (~/.config/kitty/current-theme.conf).
# Sourced by ~/.zshrc and by standalone scripts (project-launcher, wall-selector)
# that kitty launches directly, bypassing .zshrc.
# Prompt glyph and color match the zsh prompt (bold green ❯, color2 in kitty).
export FZF_DEFAULT_OPTS="
	--color=fg:#908caa,bg:#14121d,hl:#ebbcba
	--color=fg+:#e0def4,bg+:#26233a,hl+:#ebbcba
	--color=border:#403d52,header:#31748f,gutter:#14121d
	--color=spinner:#f6c177,info:#9ccfd8,query:#e0def4
	--color=pointer:#c4a7e7,marker:#eb6f92,prompt:#31748f:bold
	--prompt='❯ '"

.PHONY: all sync icon fonts build watch clean a4

FONT_BASE := https://github.com/google/fonts/raw/refs/heads/main

FONTS_LIST := \
	ofl/chivomono/ChivoMono%5Bwght%5D.ttf:ChivoMono.ttf \
	ofl/dotgothic16/DotGothic16-Regular.ttf:DotGothic16-Regular.ttf

# Default target
all: fonts build

# Download fonts
fonts:
	@mkdir -p fonts
	@for item in $(FONTS_LIST); do \
	    url="$(FONT_BASE)/$${item%:*}"; \
		file="$${item#*:}"; \
		if [ ! -f "fonts/$$file" ]; then \
			echo "Downloading $$file ..."; \
			wget -q -O "fonts/$$file" "$$url"; \
		fi; \
	done

# Build the PDF
build: fonts
	typst compile --font-path fonts main.typ

# Watch for changes and rebuild automatically
watch: fonts
	typst watch --font-path fonts main.typ
	
# Clean generated files
clean:
	rm -f main.pdf
	rm -f fonts/*.ttf

.PHONY: project check ios-check eval

CORE := ios/Packages/KBJUCore
# Папка .build пакета сюда не входит: там сгенерированный код.
SWIFT_DIRS := $(wildcard ios/App ios/Storage ios/DesignSystem ios/Features ios/Tests ios/UITests \
	$(CORE)/Package.swift $(CORE)/Sources $(CORE)/Tests)

# Создаёт ios/KBJU.xcodeproj из ios/project.yml
project:
	cd ios && xcodegen generate --quiet

# Быстрая проверка: форматирование и тесты логики, без симулятора
check:
	swift format lint --strict --recursive $(SWIFT_DIRS)
	swift test --package-path $(CORE)

# Сборка и тесты в симуляторе
ios-check: project
	udid=$$(/usr/bin/python3 scripts/pick-simulator.py) && \
	xcodebuild test -quiet \
		-project ios/KBJU.xcodeproj -scheme KBJU \
		-destination "id=$$udid" \
		-derivedDataPath ios/build/DerivedData && \
	echo "ios-check: сборка и тесты прошли"

# Качество распознавания на своих фото. ТРАТИТ ДНЕВНОЙ ЛИМИТ GEMINI, запускает только владелец
eval:
	swift run --package-path $(CORE) kbju-eval $(CURDIR)/eval/cases.json

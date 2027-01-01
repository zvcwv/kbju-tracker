.PHONY: project check ios-check ui-check eval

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

# Один симулятор: несколько копий сразу перегружают Mac и работают медленнее
define simulator-test
	udid=$$(/usr/bin/python3 scripts/pick-simulator.py) && \
	xcodebuild test -quiet \
		-project ios/KBJU.xcodeproj -scheme KBJU \
		-destination "id=$$udid" -parallel-testing-enabled NO \
		-derivedDataPath ios/build/DerivedData -only-testing:$(1) && \
	echo "$@: сборка и тесты прошли"
endef

# Сборка и тесты приложения в симуляторе
ios-check: project
	$(call simulator-test,KBJUTests)

# Экраны целиком и доступность, около 15 минут. Во время прогона не трогай симулятор
ui-check: project
	$(call simulator-test,KBJUUITests)

# Качество распознавания на своих фото. ТРАТИТ ДНЕВНОЙ ЛИМИТ GEMINI, запускает только владелец
eval:
	swift run --package-path $(CORE) kbju-eval $(CURDIR)/eval/cases.json

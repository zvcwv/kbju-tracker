.PHONY: project check ios-check

CORE := ios/Packages/KBJUCore

# Создаёт ios/KBJU.xcodeproj из ios/project.yml
project:
	cd ios && xcodegen generate --quiet

# Быстрая проверка: форматирование и тесты логики, без симулятора
check:
	swift format lint --strict --recursive ios/App ios/Tests $(wildcard ios/Packages)
	@if [ -f $(CORE)/Package.swift ]; then swift test --package-path $(CORE); \
	else echo "KBJUCore ещё нет, тесты пакета пропущены"; fi

# Сборка и тесты в симуляторе
ios-check: project
	udid=$$(/usr/bin/python3 scripts/pick-simulator.py) && \
	xcodebuild test -quiet \
		-project ios/KBJU.xcodeproj -scheme KBJU \
		-destination "id=$$udid" \
		-derivedDataPath ios/build/DerivedData && \
	echo "ios-check: сборка и тесты прошли"

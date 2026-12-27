/* Test the patched battery driver without loading a kernel or touching a PMIC. */
#include <assert.h>
#include <errno.h>
#include <string.h>

#define BIT(n) (1U << (n))
#define GENMASK(h, l) ((BIT((h) + 1) - 1) & ~(BIT(l) - 1))
#define dev_warn_once(...) ((void)0)
#define of_device_is_compatible(node, name) (!strcmp(node, name))

struct regmap {
	int value[256];
	int auxiliary_reads;
};

struct device {
	struct device *parent;
	const char *of_node;
};

struct axp20x_batt_ps {
	struct regmap *regmap;
	struct device *dev;
};

static int regmap_read(struct regmap *map, unsigned int reg, unsigned int *val)
{
	assert(reg == 0xb9);
	if (map->value[reg] < 0)
		return -EIO;
	*val = map->value[reg];
	return 0;
}

static int regmap_read_bypassed(struct regmap *map, unsigned int reg, unsigned int *val)
{
	assert(reg == 0xe0 || reg == 0xe2 || reg == 0xe4 || reg == 0xe5);
	map->auxiliary_reads++;
	if (map->value[reg] < 0)
		return -EIO;
	*val = map->value[reg];
	return 0;
}

#include "gauge.h"

static int read_gauge(struct regmap *map, const char *compatible)
{
	struct device pmic = { .of_node = compatible };
	struct device supply = { .parent = &pmic };
	struct axp20x_batt_ps batt = { .regmap = map, .dev = &supply };
	unsigned int value;
	int ret = axp20x_read_gauge(&batt, &value);

	return ret ? ret : (int)value;
}

int main(void)
{
	const char *chip = "x-powers,axp228";
	struct regmap map = { .value = {
		[0xb9] = 0xe4, [0xe0] = 0x90, [0xe2] = 0xc0,
		[0xe4] = 0x98, [0xe5] = 0xe4,
	} };

	/* Only a valid saturated reading on an AXP228 may trigger extra I/O. */
	assert(read_gauge(&map, "x-powers,axp223") == 0xe4);
	for (int i = -1; i <= 255; i++) {
		if (i == 0xe4)
			continue;
		map.value[0xb9] = i;
		assert(read_gauge(&map, chip) == (i < 0 ? -EIO : i));
	}
	assert(map.auxiliary_reads == 0);
	map.value[0xb9] = 0xe4;
	assert(read_gauge(&map, chip) == 0x98);

	/* Missing data, a normal full battery or a small overshoot keep the gauge. */
	const int cases[][2] = {
		{0xe0, -1}, {0xe2, -1}, {0xe4, -1}, {0xe5, -1},
		{0xe0, 0x10}, {0xe0, 0x80}, {0xe0, 0xff}, {0xe2, 0x40},
		{0xe2, 0x8f}, {0xe2, 0x90}, {0xe2, 0x91},
		{0xe5, 0xe3}, {0xe5, 0x64}, {0xe4, 0x20}, {0xe4, 0xe5},
	};
	for (unsigned int i = 0; i < sizeof(cases) / sizeof(cases[0]); i++) {
		struct regmap sample = map;
		sample.value[cases[i][0]] = cases[i][1];
		assert(read_gauge(&sample, chip) == 0xe4);
	}
	map.value[0xe2] = 0x92;
	for (int pct = 0; pct <= 100; pct++) {
		map.value[0xe4] = 0x80 | pct;
		assert(read_gauge(&map, chip) == (0x80 | pct));
	}
	return 0;
}

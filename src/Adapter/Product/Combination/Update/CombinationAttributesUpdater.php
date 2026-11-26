<?php
/**
 * For the full copyright and license information, please view the
 * docs/licenses/LICENSE.txt file that was distributed with this source code.
 */

declare(strict_types=1);

namespace PrestaShop\PrestaShop\Adapter\Product\Combination\Update;

use PrestaShop\PrestaShop\Adapter\Attribute\Repository\AttributeRepository;
use PrestaShop\PrestaShop\Adapter\AttributeGroup\Repository\AttributeGroupRepository;
use PrestaShop\PrestaShop\Adapter\Product\Combination\Repository\CombinationRepository;
use PrestaShop\PrestaShop\Adapter\Product\Repository\ProductRepository;
use PrestaShop\PrestaShop\Adapter\Product\Update\ProductIndexationUpdater;
use PrestaShop\PrestaShop\Core\Domain\AttributeGroup\Attribute\ValueObject\AttributeId;
use PrestaShop\PrestaShop\Core\Domain\AttributeGroup\ValueObject\AttributeGroupId;
use PrestaShop\PrestaShop\Core\Domain\Product\Combination\Exception\CannotAddAttributeToCombinationsException;
use PrestaShop\PrestaShop\Core\Domain\Product\Combination\ValueObject\CombinationId;
use PrestaShop\PrestaShop\Core\Domain\Product\Exception\InvalidProductTypeException;
use PrestaShop\PrestaShop\Core\Domain\Product\ValueObject\ProductId;
use PrestaShop\PrestaShop\Core\Domain\Product\ValueObject\ProductType;
use PrestaShop\PrestaShop\Core\Domain\Shop\Exception\ShopAssociationNotFound;
use PrestaShop\PrestaShop\Core\Domain\Shop\ValueObject\ShopConstraint;
use PrestaShop\PrestaShop\Core\Exception\CoreException;
use PrestaShop\PrestaShop\Core\Hook\HookDispatcherInterface;
use PrestaShopException;
use SpecificPriceRule;

/**
 * Changes the attributes of existing combinations while keeping their ids, so everything attached to them
 * (references, prices, stock, images, specific prices, carts) is kept.
 */
final class CombinationAttributesUpdater
{
    public function __construct(
        private readonly CombinationRepository $combinationRepository,
        private readonly ProductRepository $productRepository,
        private readonly AttributeRepository $attributeRepository,
        private readonly AttributeGroupRepository $attributeGroupRepository,
        private readonly ProductIndexationUpdater $productIndexationUpdater,
        private readonly HookDispatcherInterface $hookDispatcher
    ) {
    }

    /**
     * Adds the attribute to every combination of the product which has no value in the attribute's group yet.
     * Everything is checked before the first combination is updated.
     *
     * @return CombinationId[] the updated combinations
     *
     * @throws CannotAddAttributeToCombinationsException
     * @throws InvalidProductTypeException
     */
    public function addAttributeToProductCombinations(ProductId $productId, AttributeId $attributeId): array
    {
        if ($this->productRepository->getProductType($productId)->getValue() !== ProductType::TYPE_COMBINATIONS) {
            throw new InvalidProductTypeException(InvalidProductTypeException::EXPECTED_COMBINATIONS_TYPE);
        }

        $attributeGroupId = (int) $this->attributeRepository->get($attributeId)->id_attribute_group;
        $attributeGroupIdsByCombination = $this->combinationRepository->getAttributeGroupIdsByCombination($productId);
        $this->assertCombinationsShareAttributeGroups($productId, $attributeGroupIdsByCombination, $attributeGroupId);

        $newAttributeIdsByCombination = [];
        foreach ($attributeGroupIdsByCombination as $combinationId => $attributeGroupIds) {
            if (in_array($attributeGroupId, $attributeGroupIds, true)) {
                continue;
            }

            $newAttributeIdsByCombination[$combinationId] = array_merge(array_keys($attributeGroupIds), [$attributeId->getValue()]);
        }

        if (empty($newAttributeIdsByCombination)) {
            return [];
        }

        $this->assertAttributeExistsInCombinationShops(
            $attributeId,
            new AttributeGroupId($attributeGroupId),
            array_keys($newAttributeIdsByCombination)
        );
        $this->assertAttributeSetsAreFree($productId, $newAttributeIdsByCombination);

        $updatedCombinationIds = [];
        foreach ($newAttributeIdsByCombination as $combinationId => $newAttributeIds) {
            $updatedCombinationId = new CombinationId($combinationId);
            $this->combinationRepository->saveProductAttributeAssociation($updatedCombinationId, [$attributeId->getValue()]);
            $this->hookDispatcher->dispatchWithParameters(
                'actionAttributeCombinationSave',
                ['id_product_attribute' => $combinationId, 'id_attributes' => $newAttributeIds]
            );
            $updatedCombinationIds[] = $updatedCombinationId;
        }

        // Catalog price rules can be restricted to some attributes, and the search index contains the attribute names
        $this->applySpecificPriceRules($productId);
        $this->updateIndexation($productId);

        return $updatedCombinationIds;
    }

    /**
     * Combinations using different groups cannot be completed with the generator without creating unexpected ones,
     * e.g. [S] and [M, Cotton] would give [S, Cotton, Blue]. The group being added is ignored, as some combinations
     * may already have a value in it.
     *
     * @param array<int, array<int, int>> $attributeGroupIdsByCombination
     *
     * @throws CannotAddAttributeToCombinationsException
     */
    private function assertCombinationsShareAttributeGroups(
        ProductId $productId,
        array $attributeGroupIdsByCombination,
        int $addedAttributeGroupId
    ): void {
        $sharedAttributeGroupIds = null;
        foreach ($attributeGroupIdsByCombination as $attributeGroupIds) {
            $otherAttributeGroupIds = array_values(array_diff(array_unique($attributeGroupIds), [$addedAttributeGroupId]));
            sort($otherAttributeGroupIds);

            if (null !== $sharedAttributeGroupIds && $otherAttributeGroupIds !== $sharedAttributeGroupIds) {
                throw new CannotAddAttributeToCombinationsException(
                    sprintf('The combinations of product %d do not all use the same attribute groups', $productId->getValue()),
                    CannotAddAttributeToCombinationsException::COMBINATIONS_USE_DIFFERENT_ATTRIBUTE_GROUPS
                );
            }

            $sharedAttributeGroupIds = $otherAttributeGroupIds;
        }
    }

    /**
     * @param int[] $combinationIds
     *
     * @throws CannotAddAttributeToCombinationsException
     */
    private function assertAttributeExistsInCombinationShops(
        AttributeId $attributeId,
        AttributeGroupId $attributeGroupId,
        array $combinationIds
    ): void {
        $shopIds = [];
        foreach ($combinationIds as $combinationId) {
            foreach ($this->combinationRepository->getAssociatedShopIds(new CombinationId($combinationId)) as $shopId) {
                $shopIds[$shopId->getValue()] = $shopId;
            }
        }

        // The shop associations are compared as ordered lists
        ksort($shopIds);

        try {
            $this->attributeGroupRepository->assertExistsInEveryShop([$attributeGroupId], array_values($shopIds));
            $this->attributeRepository->assertExistsInEveryShop([$attributeId], array_values($shopIds));
        } catch (ShopAssociationNotFound $e) {
            throw new CannotAddAttributeToCombinationsException(
                sprintf('Attribute %d or its group is not associated with every shop of the combinations', $attributeId->getValue()),
                CannotAddAttributeToCombinationsException::ATTRIBUTE_MISSING_IN_COMBINATION_SHOPS,
                $e
            );
        }
    }

    /**
     * @param array<int, int[]> $newAttributeIdsByCombination
     *
     * @throws CannotAddAttributeToCombinationsException
     */
    private function assertAttributeSetsAreFree(ProductId $productId, array $newAttributeIdsByCombination): void
    {
        $newAttributeSets = [];
        foreach ($newAttributeIdsByCombination as $combinationId => $newAttributeIds) {
            sort($newAttributeIds);
            $attributeSet = implode('-', $newAttributeIds);
            $existingCombinationId = $this->combinationRepository->findCombinationIdByAttributes($productId, $newAttributeIds);

            if (null !== $existingCombinationId || isset($newAttributeSets[$attributeSet])) {
                throw new CannotAddAttributeToCombinationsException(
                    sprintf(
                        'Cannot update combination %d, another combination of product %d would have the same attributes',
                        $combinationId,
                        $productId->getValue()
                    ),
                    CannotAddAttributeToCombinationsException::COMBINATION_ALREADY_EXISTS
                );
            }

            $newAttributeSets[$attributeSet] = true;
        }
    }

    /**
     * @throws CoreException
     */
    private function applySpecificPriceRules(ProductId $productId): void
    {
        try {
            SpecificPriceRule::applyAllRules([$productId->getValue()]);
        } catch (PrestaShopException $e) {
            throw new CoreException('Error occurred when trying to apply specific prices rules', 0, $e);
        }
    }

    private function updateIndexation(ProductId $productId): void
    {
        foreach ($this->productRepository->getAssociatedShopIds($productId) as $shopId) {
            $this->productIndexationUpdater->updateIndexation(
                $this->productRepository->get($productId, $shopId),
                ShopConstraint::shop($shopId->getValue())
            );
        }
    }
}

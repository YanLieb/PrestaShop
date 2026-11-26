<?php
/**
 * For the full copyright and license information, please view the
 * docs/licenses/LICENSE.txt file that was distributed with this source code.
 */

declare(strict_types=1);

namespace PrestaShop\PrestaShop\Core\Domain\Product\Combination\Command;

use PrestaShop\PrestaShop\Core\Domain\AttributeGroup\Attribute\ValueObject\AttributeId;
use PrestaShop\PrestaShop\Core\Domain\Product\ValueObject\ProductId;

/**
 * Adds an attribute to every existing combination of a product that has no value yet in the attribute's group,
 * so a new attribute group can be introduced without recreating the combinations.
 *
 * Combination attributes are not shop-scoped, so every combination of the product is concerned whatever the shop.
 */
final class AddAttributeToProductCombinationsCommand
{
    private ProductId $productId;

    private AttributeId $attributeId;

    public function __construct(int $productId, int $attributeId)
    {
        $this->productId = new ProductId($productId);
        $this->attributeId = new AttributeId($attributeId);
    }

    public function getProductId(): ProductId
    {
        return $this->productId;
    }

    public function getAttributeId(): AttributeId
    {
        return $this->attributeId;
    }
}

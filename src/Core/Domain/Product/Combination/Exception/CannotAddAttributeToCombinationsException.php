<?php
/**
 * For the full copyright and license information, please view the
 * docs/licenses/LICENSE.txt file that was distributed with this source code.
 */

declare(strict_types=1);

namespace PrestaShop\PrestaShop\Core\Domain\Product\Combination\Exception;

final class CannotAddAttributeToCombinationsException extends CombinationException
{
    /**
     * When the attribute or its group is not associated with every shop of the combinations to update
     */
    public const ATTRIBUTE_MISSING_IN_COMBINATION_SHOPS = 1;

    /**
     * When adding the attribute would give a combination the attributes of another one
     */
    public const COMBINATION_ALREADY_EXISTS = 2;

    /**
     * When the combinations of the product do not all use the same attribute groups
     */
    public const COMBINATIONS_USE_DIFFERENT_ATTRIBUTE_GROUPS = 3;
}

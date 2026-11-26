<?php
/**
 * For the full copyright and license information, please view the
 * docs/licenses/LICENSE.txt file that was distributed with this source code.
 */

declare(strict_types=1);

namespace PrestaShop\PrestaShop\Core\Domain\Product\Combination\CommandHandler;

use PrestaShop\PrestaShop\Core\Domain\Product\Combination\Command\AddAttributeToProductCombinationsCommand;
use PrestaShop\PrestaShop\Core\Domain\Product\Combination\ValueObject\CombinationId;

/**
 * Defines contract to handle @see AddAttributeToProductCombinationsCommand
 */
interface AddAttributeToProductCombinationsHandlerInterface
{
    /**
     * @return CombinationId[] the updated combinations
     */
    public function handle(AddAttributeToProductCombinationsCommand $command): array;
}

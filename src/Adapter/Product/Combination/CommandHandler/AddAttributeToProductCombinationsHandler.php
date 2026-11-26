<?php
/**
 * For the full copyright and license information, please view the
 * docs/licenses/LICENSE.txt file that was distributed with this source code.
 */

declare(strict_types=1);

namespace PrestaShop\PrestaShop\Adapter\Product\Combination\CommandHandler;

use PrestaShop\PrestaShop\Adapter\Product\Combination\Update\CombinationAttributesUpdater;
use PrestaShop\PrestaShop\Core\CommandBus\Attributes\AsCommandHandler;
use PrestaShop\PrestaShop\Core\Domain\Product\Combination\Command\AddAttributeToProductCombinationsCommand;
use PrestaShop\PrestaShop\Core\Domain\Product\Combination\CommandHandler\AddAttributeToProductCombinationsHandlerInterface;

#[AsCommandHandler]
final class AddAttributeToProductCombinationsHandler implements AddAttributeToProductCombinationsHandlerInterface
{
    public function __construct(
        private readonly CombinationAttributesUpdater $combinationAttributesUpdater
    ) {
    }

    public function handle(AddAttributeToProductCombinationsCommand $command): array
    {
        return $this->combinationAttributesUpdater->addAttributeToProductCombinations(
            $command->getProductId(),
            $command->getAttributeId()
        );
    }
}
